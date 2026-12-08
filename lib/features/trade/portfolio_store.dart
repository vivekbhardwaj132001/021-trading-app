import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/money.dart';
import '../../core/storage.dart';
import '../../market/market_feed.dart';
import '../../market/stock.dart';

enum OrderSide { buy, sell }

@immutable
class Holding {
  const Holding({
    required this.symbol,
    required this.quantity,
    required this.investedPaise,
  });

  final String symbol;
  final int quantity;

  /// Total cost basis of the shares still held. The average price is derived
  /// from this so it stays exact across many buys.
  final int investedPaise;

  /// Average cost per share, rounded to the paisa for display.
  int get avgPricePaise => divRound(investedPaise, quantity);

  int currentValuePaise(int ltpPaise) => ltpPaise * quantity;
  int pnlPaise(int ltpPaise) => currentValuePaise(ltpPaise) - investedPaise;
  double pnlPercent(int ltpPaise) =>
      percentOf(pnlPaise(ltpPaise), investedPaise);

  Map<String, dynamic> toJson() => {
    'symbol': symbol,
    'qty': quantity,
    'invested': investedPaise,
  };

  static Holding fromJson(Map<String, dynamic> j) => Holding(
    symbol: j['symbol'] as String,
    quantity: j['qty'] as int,
    investedPaise: j['invested'] as int,
  );
}

@immutable
class Order {
  const Order({
    required this.id,
    required this.symbol,
    required this.side,
    required this.quantity,
    required this.pricePaise,
    required this.time,
    this.realizedPnlPaise,
  });

  final String id;
  final String symbol;
  final OrderSide side;
  final int quantity;

  /// Execution price: the LTP at the moment of submission.
  final int pricePaise;
  final DateTime time;

  /// Profit/loss booked by a sell, against the average cost.
  final int? realizedPnlPaise;

  int get valuePaise => pricePaise * quantity;

  Map<String, dynamic> toJson() => {
    'id': id,
    'symbol': symbol,
    'side': side.name,
    'qty': quantity,
    'price': pricePaise,
    'time': time.toIso8601String(),
    'realized': realizedPnlPaise,
  };

  static Order fromJson(Map<String, dynamic> j) => Order(
    id: j['id'] as String,
    symbol: j['symbol'] as String,
    side: OrderSide.values.byName(j['side'] as String),
    quantity: j['qty'] as int,
    pricePaise: j['price'] as int,
    time: DateTime.parse(j['time'] as String),
    realizedPnlPaise: j['realized'] as int?,
  );
}

/// Result of [PortfolioStore.placeOrder]: either the executed order or the
/// reason it was rejected.
class OrderResult {
  const OrderResult.success(Order this.order) : error = null;
  const OrderResult.failure(String this.error) : order = null;

  final Order? order;
  final String? error;
  bool get isSuccess => order != null;
}

/// Largest quantity accepted in a single order; keeps values far away from
/// integer overflow and catches fat-finger input.
const int kMaxOrderQuantity = 100000;

/// Parses the quantity text field. Only whole, positive share counts are
/// allowed. Returns the quantity or throws a [FormatException] with a
/// user-facing message.
int parseQuantity(String raw) {
  final text = raw.trim();
  if (text.isEmpty) throw const FormatException('Enter a quantity');
  if (text.startsWith('-')) {
    throw const FormatException('Quantity cannot be negative');
  }
  if (text.contains('.') || text.contains(',')) {
    throw const FormatException('Quantity must be a whole number of shares');
  }
  final value = int.tryParse(text);
  if (value == null) throw const FormatException('Quantity must be a number');
  if (value == 0) throw const FormatException('Quantity must be at least 1');
  if (value > kMaxOrderQuantity) {
    throw FormatException(
      'Maximum ${groupIndian(kMaxOrderQuantity)} shares per order',
    );
  }
  return value;
}

/// Checks a parsed order against balance / holdings at a given price.
/// Returns an error message, or null when the order can go through.
String? checkOrder({
  required OrderSide side,
  required int quantity,
  required int ltpPaise,
  required int balancePaise,
  required int heldQuantity,
}) {
  switch (side) {
    case OrderSide.buy:
      final value = quantity * ltpPaise;
      if (value > balancePaise) {
        return 'Insufficient balance: need ${formatRupees(value)}, '
            'available ${formatRupees(balancePaise)}';
      }
    case OrderSide.sell:
      if (heldQuantity == 0) return 'You do not hold this stock';
      if (quantity > heldQuantity) {
        return 'You can sell at most $heldQuantity shares';
      }
  }
  return null;
}

/// Wallet, holdings and order history. Executes simulated market orders at
/// the live LTP read from the [MarketFeed] at submit time.
class PortfolioStore extends ChangeNotifier {
  PortfolioStore(this._storage, this._feed);

  static const storageKey = 'portfolio.v1';
  static const int startingBalancePaise = 1000000 * paisePerRupee; // ₹10,00,000

  final KeyValueStore _storage;
  final MarketFeed _feed;

  int _balancePaise = startingBalancePaise;
  final Map<String, Holding> _holdings = {};
  List<Order> _orders = [];

  int get balancePaise => _balancePaise;
  List<Holding> get holdings => List.unmodifiable(_holdings.values);
  List<Order> get orders => List.unmodifiable(_orders);
  Holding? holdingFor(String symbol) => _holdings[symbol];
  int heldQuantity(String symbol) => _holdings[symbol]?.quantity ?? 0;

  void load() {
    final raw = _storage.read(storageKey);
    if (raw == null) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      _balancePaise = j['balance'] as int;
      _holdings
        ..clear()
        ..addEntries(
          [
                for (final h in j['holdings'] as List)
                  Holding.fromJson(h as Map<String, dynamic>),
              ]
              .where((h) => isKnownSymbol(h.symbol) && h.quantity > 0)
              .map((h) => MapEntry(h.symbol, h)),
        );
      _orders = [
        for (final o in j['orders'] as List)
          Order.fromJson(o as Map<String, dynamic>),
      ];
    } catch (e) {
      debugPrint('Ignoring unreadable portfolio: $e');
    }
    notifyListeners();
  }

  /// Executes a market order for [quantityText] shares of [symbol].
  OrderResult placeOrder({
    required String symbol,
    required OrderSide side,
    required String quantityText,
    DateTime? now,
  }) {
    final int quantity;
    try {
      quantity = parseQuantity(quantityText);
    } on FormatException catch (e) {
      return OrderResult.failure(e.message);
    }

    // The fill price is whatever the feed says at this exact moment.
    final ltp = _feed.quote(symbol).ltpPaise;
    final error = checkOrder(
      side: side,
      quantity: quantity,
      ltpPaise: ltp,
      balancePaise: _balancePaise,
      heldQuantity: heldQuantity(symbol),
    );
    if (error != null) return OrderResult.failure(error);

    final value = quantity * ltp;
    int? realized;
    final existing = _holdings[symbol];
    switch (side) {
      case OrderSide.buy:
        _balancePaise -= value;
        _holdings[symbol] = Holding(
          symbol: symbol,
          quantity: (existing?.quantity ?? 0) + quantity,
          investedPaise: (existing?.investedPaise ?? 0) + value,
        );
      case OrderSide.sell:
        final held = existing!;
        final remaining = held.quantity - quantity;
        // Release cost basis proportionally; the last share takes whatever
        // is left so the books always balance to the paisa.
        final releasedCost = remaining == 0
            ? held.investedPaise
            : divRound(held.investedPaise * quantity, held.quantity);
        realized = value - releasedCost;
        _balancePaise += value;
        if (remaining == 0) {
          _holdings.remove(symbol);
        } else {
          _holdings[symbol] = Holding(
            symbol: symbol,
            quantity: remaining,
            investedPaise: held.investedPaise - releasedCost,
          );
        }
    }

    final time = now ?? DateTime.now();
    final order = Order(
      id: '${time.microsecondsSinceEpoch}',
      symbol: symbol,
      side: side,
      quantity: quantity,
      pricePaise: ltp,
      time: time,
      realizedPnlPaise: realized,
    );
    _orders = [order, ..._orders];
    _commit();
    return OrderResult.success(order);
  }

  /// Clears wallet, holdings and orders back to the starting state.
  void reset() {
    _balancePaise = startingBalancePaise;
    _holdings.clear();
    _orders = [];
    _commit();
  }

  void _commit() {
    notifyListeners();
    _storage.write(
      storageKey,
      jsonEncode({
        'balance': _balancePaise,
        'holdings': [for (final h in _holdings.values) h.toJson()],
        'orders': [for (final o in _orders) o.toJson()],
      }),
    );
  }
}
