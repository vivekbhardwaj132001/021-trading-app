import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'quote.dart';
import 'stock.dart';

/// Mock real-time market-data feed and the single source of prices for the
/// whole app.
///
/// Every symbol has its own [ValueNotifier], so a tick only notifies the
/// widgets bound to that symbol: rows for other stocks are not rebuilt.
///
/// Prices follow a bounded random walk on the NSE tick size (₹0.05) and are
/// kept inside a ±20% band around the previous close.
class MarketFeed {
  MarketFeed({
    List<Stock> stocks = kStocks,
    double ticksPerSecondPerStock = 2,
    Random? random,
  })  : _random = random ?? Random(),
        _symbols = [for (final s in stocks) s.symbol],
        tickRate = ValueNotifier(ticksPerSecondPerStock) {
    for (final s in stocks) {
      _quotes[s.symbol] = ValueNotifier(
        Quote(
          symbol: s.symbol,
          ltpPaise: s.basePricePaise,
          prevClosePaise: s.basePricePaise,
        ),
      );
    }
    tickRate.addListener(_reschedule);
  }

  static const int tickSizePaise = 5;
  static const double maxStepFraction = 0.0012; // ±0.12% per tick
  static const double circuitFraction = 0.20;

  /// Preset rates (ticks per second, per stock) offered in the debug sheet.
  /// 5 and 10 are the stress levels (50 and 100 ticks/sec overall).
  static const List<double> presetRates = [0.5, 1, 2, 5, 10];

  final Random _random;
  final List<String> _symbols;
  final Map<String, ValueNotifier<Quote>> _quotes = {};
  final ValueNotifier<double> tickRate;
  final ValueNotifier<bool> running = ValueNotifier(false);

  Timer? _timer;
  int _totalTicks = 0;

  List<String> get symbols => List.unmodifiable(_symbols);
  int get totalTicks => _totalTicks;

  /// Live, listenable quote for [symbol].
  ValueListenable<Quote> watch(String symbol) {
    final notifier = _quotes[symbol];
    if (notifier == null) {
      throw ArgumentError.value(symbol, 'symbol', 'Unknown instrument');
    }
    return notifier;
  }

  /// Current quote snapshot; read this at the moment an order executes.
  Quote quote(String symbol) => watch(symbol).value;

  void start() {
    if (running.value) return;
    running.value = true;
    _reschedule();
  }

  void stop() {
    running.value = false;
    _timer?.cancel();
    _timer = null;
  }

  void dispose() {
    stop();
    tickRate.removeListener(_reschedule);
    tickRate.dispose();
    running.dispose();
    for (final n in _quotes.values) {
      n.dispose();
    }
  }

  /// One timer drives the whole feed. Its period is chosen so that, on
  /// average, each stock receives [tickRate] ticks per second, e.g. 5/s per
  /// stock × 10 stocks = one tick every 20 ms.
  void _reschedule() {
    _timer?.cancel();
    _timer = null;
    if (!running.value) return;
    final perSecondOverall = tickRate.value * _symbols.length;
    if (perSecondOverall <= 0) return;
    final period = Duration(microseconds: (1e6 / perSecondOverall).round());
    _timer = Timer.periodic(period, (_) => tick());
  }

  /// Advances one random symbol by one step. Public for tests and so the
  /// feed can be driven manually.
  void tick([String? symbol]) {
    final target = symbol ?? _symbols[_random.nextInt(_symbols.length)];
    final notifier = _quotes[target]!;
    notifier.value = notifier.value.next(_nextPrice(notifier.value));
    _totalTicks++;
  }

  int _nextPrice(Quote q) {
    final step = (_random.nextDouble() * 2 - 1) * maxStepFraction;
    var ticks = (q.ltpPaise * step / tickSizePaise).round();
    if (ticks == 0) ticks = _random.nextBool() ? 1 : -1;
    final band = (q.prevClosePaise * circuitFraction).round();
    final low = q.prevClosePaise - band;
    final high = q.prevClosePaise + band;
    final next = q.ltpPaise + ticks * tickSizePaise;
    // Reflect off the circuit limits instead of sticking to them.
    if (next < low || next > high) return q.ltpPaise - ticks * tickSizePaise;
    return next;
  }
}
