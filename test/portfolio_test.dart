import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/storage.dart';
import 'package:trading_app/features/trade/portfolio_store.dart';
import 'package:trading_app/market/market_feed.dart';
import 'package:trading_app/market/stock.dart';

void main() {
  late MarketFeed feed;
  late MemoryStore storage;
  late PortfolioStore portfolio;

  setUp(() {
    feed = MarketFeed(
      random: Random(1),
    ); // not started: prices only move when we tick
    storage = MemoryStore();
    portfolio = PortfolioStore(storage, feed)..load();
  });

  tearDown(() => feed.dispose());

  int ltp(String s) => feed.quote(s).ltpPaise;

  group('parseQuantity', () {
    test(
      'accepts whole positive numbers',
      () => expect(parseQuantity(' 12 '), 12),
    );
    for (final bad in ['', '0', '-3', '1.5', '2,000', 'abc', '100001']) {
      test(
        'rejects "$bad"',
        () => expect(() => parseQuantity(bad), throwsFormatException),
      );
    }
  });

  test('buy deducts qty × LTP at submit and creates a holding', () {
    final price = ltp('TCS');
    final r = portfolio.placeOrder(
      symbol: 'TCS',
      side: OrderSide.buy,
      quantityText: '3',
    );
    expect(r.isSuccess, isTrue);
    expect(r.order!.pricePaise, price);
    expect(
      portfolio.balancePaise,
      PortfolioStore.startingBalancePaise - 3 * price,
    );
    expect(portfolio.holdingFor('TCS')!.quantity, 3);
    expect(portfolio.holdingFor('TCS')!.investedPaise, 3 * price);
  });

  test('fills at the price at submit time, not when the form opened', () {
    final opened = ltp('INFY');
    for (var i = 0; i < 20; i++) {
      feed.tick('INFY');
    }
    final r = portfolio.placeOrder(
      symbol: 'INFY',
      side: OrderSide.buy,
      quantityText: '1',
    );
    expect(r.order!.pricePaise, ltp('INFY'));
    expect(r.order!.pricePaise, isNot(opened));
  });

  test('second buy updates quantity and average price exactly', () {
    portfolio.placeOrder(
      symbol: 'ITC',
      side: OrderSide.buy,
      quantityText: '10',
    );
    final first = ltp('ITC');
    for (var i = 0; i < 7; i++) {
      feed.tick('ITC');
    }
    final second = ltp('ITC');
    portfolio.placeOrder(symbol: 'ITC', side: OrderSide.buy, quantityText: '5');
    final h = portfolio.holdingFor('ITC')!;
    expect(h.quantity, 15);
    expect(h.investedPaise, 10 * first + 5 * second);
  });

  test('blocks buy above balance', () {
    final r = portfolio.placeOrder(
      symbol: 'LT',
      side: OrderSide.buy,
      quantityText: '100000',
    );
    expect(r.isSuccess, isFalse);
    expect(r.error, contains('Insufficient balance'));
    expect(portfolio.balancePaise, PortfolioStore.startingBalancePaise);
  });

  test('blocks selling more than held, or something not held', () {
    expect(
      portfolio
          .placeOrder(symbol: 'SBIN', side: OrderSide.sell, quantityText: '1')
          .error,
      'You do not hold this stock',
    );
    portfolio.placeOrder(
      symbol: 'SBIN',
      side: OrderSide.buy,
      quantityText: '2',
    );
    expect(
      portfolio
          .placeOrder(symbol: 'SBIN', side: OrderSide.sell, quantityText: '3')
          .error,
      'You can sell at most 2 shares',
    );
  });

  test(
    'partial sell keeps avg cost, full sell removes holding, books balance',
    () {
      portfolio.placeOrder(
        symbol: 'AXISBANK',
        side: OrderSide.buy,
        quantityText: '3',
      );
      final cost = portfolio.holdingFor('AXISBANK')!.investedPaise;
      feed.tick('AXISBANK');
      final sell1 = portfolio.placeOrder(
        symbol: 'AXISBANK',
        side: OrderSide.sell,
        quantityText: '1',
      );
      expect(portfolio.holdingFor('AXISBANK')!.quantity, 2);
      feed.tick('AXISBANK');
      final sell2 = portfolio.placeOrder(
        symbol: 'AXISBANK',
        side: OrderSide.sell,
        quantityText: '2',
      );
      expect(portfolio.holdingFor('AXISBANK'), isNull);

      final proceeds = sell1.order!.valuePaise + sell2.order!.valuePaise;
      expect(
        sell1.order!.realizedPnlPaise! + sell2.order!.realizedPnlPaise!,
        proceeds - cost,
      );
      expect(
        portfolio.balancePaise,
        PortfolioStore.startingBalancePaise - cost + proceeds,
      );
    },
  );

  test('wallet, holdings and orders persist across restarts', () {
    portfolio.placeOrder(
      symbol: 'HDFCBANK',
      side: OrderSide.buy,
      quantityText: '4',
    );
    final reloaded = PortfolioStore(storage, feed)..load();
    expect(reloaded.balancePaise, portfolio.balancePaise);
    expect(reloaded.holdingFor('HDFCBANK')!.quantity, 4);
    expect(reloaded.orders.single.symbol, 'HDFCBANK');
  });

  test('corrupt saved data falls back to a fresh account', () {
    storage.data[PortfolioStore.storageKey] = '{not json';
    final reloaded = PortfolioStore(storage, feed)..load();
    expect(reloaded.balancePaise, PortfolioStore.startingBalancePaise);
  });

  test('summary equals sum of rows for all 10 stocks', () {
    for (final s in kStocks) {
      portfolio.placeOrder(
        symbol: s.symbol,
        side: OrderSide.buy,
        quantityText: '7',
      );
    }
    for (var i = 0; i < 500; i++) {
      feed.tick();
    }
    var rowsPnl = 0;
    var invested = 0;
    var current = 0;
    for (final h in portfolio.holdings) {
      rowsPnl += h.pnlPaise(ltp(h.symbol));
      invested += h.investedPaise;
      current += h.currentValuePaise(ltp(h.symbol));
    }
    expect(current - invested, rowsPnl);
    expect(
      jsonDecode(storage.data[PortfolioStore.storageKey]!)['holdings'],
      hasLength(10),
    );
  });
}
