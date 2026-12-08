import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../core/money.dart';
import '../../market/market_feed.dart';
import '../../market/stock.dart';
import '../../widgets/quote_row.dart';
import '../../widgets/stock_avatar.dart';
import '../../widgets/trade_colors.dart';
import '../settings/feed_settings_sheet.dart';
import '../trade/order_ticket_screen.dart';
import '../trade/portfolio_store.dart';

/// Market overview: a live "pulse" header and all 10 stocks streaming.
///
/// Rows are built once; each row's price block subscribes to its own
/// symbol, so a tick repaints exactly one cell.
class MarketsScreen extends StatelessWidget {
  const MarketsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final feed = AppScope.of(context).feed;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Markets'),
        actions: [
          _LiveBadge(feed: feed),
          IconButton(
            tooltip: 'Feed settings',
            icon: const Icon(Icons.tune),
            onPressed: () => showFeedSettings(context),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          _MarketPulse(feed: feed),
          const _SectionTitle('NIFTY heavyweights'),
          SectionCard(
            child: Column(
              children: [
                for (var i = 0; i < kStocks.length; i++) ...[
                  if (i > 0) const Divider(indent: 66),
                  QuoteRow(
                    key: ValueKey(kStocks[i].symbol),
                    symbol: kStocks[i].symbol,
                    onTap: () => openOrderTicket(
                      context,
                      symbol: kStocks[i].symbol,
                      side: OrderSide.buy,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
    child: Text(
      text.toUpperCase(),
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

/// Pulsing "LIVE" dot with the current tick rate, or "PAUSED".
class _LiveBadge extends StatelessWidget {
  const _LiveBadge({required this.feed});
  final MarketFeed feed;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([feed.tickRate, feed.running]),
      builder: (context, _) {
        final live = feed.running.value;
        final color = live
            ? TradeColors.of(context).gain
            : Theme.of(context).colorScheme.outline;
        final rate = feed.tickRate.value;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.circle, size: 8, color: color),
              const SizedBox(width: 6),
              Text(
                live
                    ? 'LIVE · ${rate == rate.roundToDouble() ? rate.toInt() : rate}/s'
                    : 'PAUSED',
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: color, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Live breadth: advancers vs decliners, plus the top gainer and loser.
/// One widget listening to all 10 symbols; cheap to rebuild.
class _MarketPulse extends StatelessWidget {
  const _MarketPulse({required this.feed});
  final MarketFeed feed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = TradeColors.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        for (final s in kStocks) feed.watch(s.symbol),
      ]),
      builder: (context, _) {
        final quotes = [for (final s in kStocks) feed.quote(s.symbol)];
        final up = quotes.where((q) => q.changePaise > 0).length;
        final down = quotes.where((q) => q.changePaise < 0).length;
        final flat = quotes.length - up - down;
        final sorted = [...quotes]
          ..sort((a, b) => b.changePercent.compareTo(a.changePercent));
        final top = sorted.first;
        final bottom = sorted.last;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text('Market pulse', style: theme.textTheme.titleMedium),
                      const Spacer(),
                      Text(
                        '$up up · $down down${flat > 0 ? ' · $flat flat' : ''}',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: SizedBox(
                      height: 8,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (up > 0)
                            Expanded(
                              flex: up,
                              child: ColoredBox(color: colors.gain),
                            ),
                          if (flat > 0)
                            Expanded(
                              flex: flat,
                              child: ColoredBox(
                                color: theme.colorScheme.outlineVariant,
                              ),
                            ),
                          if (down > 0)
                            Expanded(
                              flex: down,
                              child: ColoredBox(color: colors.loss),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _Mover(
                          label: 'Top gainer',
                          symbol: top.symbol,
                          percent: top.changePercent,
                          sign: top.changePaise,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _Mover(
                          label: 'Top loser',
                          symbol: bottom.symbol,
                          percent: bottom.changePercent,
                          sign: bottom.changePaise,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Mover extends StatelessWidget {
  const _Mover({
    required this.label,
    required this.symbol,
    required this.percent,
    required this.sign,
  });

  final String label;
  final String symbol;
  final double percent;
  final int sign;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = TradeColors.of(context)
        .forValue(sign, theme.colorScheme.onSurfaceVariant);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          StockAvatar(symbol, size: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(symbol, style: theme.textTheme.titleSmall),
                ),
                Text(
                  formatPercent(percent),
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
