import 'dart:math';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/market/market_feed.dart';
import 'package:trading_app/market/stock.dart';

void main() {
  test('a tick only notifies that symbol', () {
    final feed = MarketFeed(random: Random(3));
    var tcs = 0, infy = 0;
    feed.watch('TCS').addListener(() => tcs++);
    feed.watch('INFY').addListener(() => infy++);
    feed.tick('TCS');
    expect(tcs, 1);
    expect(infy, 0);
    feed.dispose();
  });

  test('prices stay on the 5 paise tick and inside the ±20% band', () {
    final feed = MarketFeed(random: Random(7));
    for (var i = 0; i < 20000; i++) {
      feed.tick();
    }
    for (final s in kStocks) {
      final q = feed.quote(s.symbol);
      expect(q.ltpPaise % MarketFeed.tickSizePaise, 0);
      expect(
        (q.ltpPaise - s.basePricePaise).abs(),
        lessThanOrEqualTo((s.basePricePaise * 0.2).round()),
      );
    }
    feed.dispose();
  });

  test('tick rate is configurable (5/s per stock = 50/s overall)', () {
    fakeAsync((async) {
      final feed = MarketFeed(ticksPerSecondPerStock: 5, random: Random(1))
        ..start();
      async.elapse(const Duration(seconds: 2));
      expect(feed.totalTicks, inInclusiveRange(99, 100));
      feed.tickRate.value = 1;
      final before = feed.totalTicks;
      async.elapse(const Duration(seconds: 1));
      expect(feed.totalTicks - before, inInclusiveRange(9, 10));
      feed.stop();
      final stopped = feed.totalTicks;
      async.elapse(const Duration(seconds: 1));
      expect(feed.totalTicks, stopped);
      feed.dispose();
    });
  });
}
