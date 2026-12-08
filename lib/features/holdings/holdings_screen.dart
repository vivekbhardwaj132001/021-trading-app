import 'dart:async';

import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../core/money.dart';
import '../../market/market_feed.dart';
import '../../market/quote.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/flash_on_tick.dart';
import '../../widgets/stock_avatar.dart';
import '../../widgets/trade_colors.dart';
import '../trade/order_ticket_screen.dart';
import '../trade/portfolio_store.dart';

enum HoldingsSort {
  pnl('P&L (high → low)'),
  symbol('Symbol (A → Z)'),
  value('Current value (high → low)');

  const HoldingsSort(this.label);
  final String label;
}

/// Sorts holdings by [sort] using the feed's current prices.
List<String> sortHoldings(
  List<Holding> holdings,
  HoldingsSort sort,
  MarketFeed feed,
) {
  int ltp(Holding h) => feed.quote(h.symbol).ltpPaise;
  final sorted = [...holdings];
  switch (sort) {
    case HoldingsSort.pnl:
      sorted.sort((a, b) {
        final c = b.pnlPaise(ltp(b)).compareTo(a.pnlPaise(ltp(a)));
        return c != 0 ? c : a.symbol.compareTo(b.symbol);
      });
    case HoldingsSort.value:
      sorted.sort((a, b) {
        final c = b
            .currentValuePaise(ltp(b))
            .compareTo(a.currentValuePaise(ltp(a)));
        return c != 0 ? c : a.symbol.compareTo(b.symbol);
      });
    case HoldingsSort.symbol:
      sorted.sort((a, b) => a.symbol.compareTo(b.symbol));
  }
  return [for (final h in sorted) h.symbol];
}

class HoldingsScreen extends StatefulWidget {
  const HoldingsScreen({super.key});

  @override
  State<HoldingsScreen> createState() => _HoldingsScreenState();
}

class _HoldingsScreenState extends State<HoldingsScreen> {
  HoldingsSort _sort = HoldingsSort.pnl;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Holdings'),
        actions: [
          PopupMenuButton<HoldingsSort>(
            tooltip: 'Sort',
            icon: const Icon(Icons.sort),
            initialValue: _sort,
            onSelected: (s) => setState(() => _sort = s),
            itemBuilder: (_) => [
              for (final s in HoldingsSort.values)
                CheckedPopupMenuItem(
                  value: s,
                  checked: s == _sort,
                  child: Text(s.label),
                ),
            ],
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: scope.portfolio,
        builder: (context, _) {
          final holdings = scope.portfolio.holdings;
          if (holdings.isEmpty) {
            return const EmptyState(
              icon: Icons.pie_chart_outline,
              title: 'No holdings yet',
              message: 'Buy a stock from Markets or a watchlist and it will show up here with live P&L.',
            );
          }
          return Column(
            children: [
              _SummaryCard(holdings: holdings, feed: scope.feed),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Row(
                  children: [
                    Text(
                      '${holdings.length} holding${holdings.length == 1 ? '' : 's'}',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const Spacer(),
                    Text(
                      'Sorted by ${_sort.label}',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _HoldingsList(
                  holdings: holdings,
                  sort: _sort,
                  feed: scope.feed,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Totals across all holdings. Recomputed from the same feed snapshot the
/// rows use, so it always equals the sum of the rows.
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.holdings, required this.feed});

  final List<Holding> holdings;
  final MarketFeed feed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const tabular = [FontFeature.tabularFigures()];
    return ListenableBuilder(
      listenable: Listenable.merge([
        for (final h in holdings) feed.watch(h.symbol),
      ]),
      builder: (context, _) {
        var invested = 0;
        var current = 0;
        for (final h in holdings) {
          invested += h.investedPaise;
          current += h.currentValuePaise(feed.quote(h.symbol).ltpPaise);
        }
        final pnl = current - invested;
        final positive = pnl >= 0;
        const onHero = Colors.white;
        return Container(
          margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF1E3FAE), Color(0xFF2F5BEA), Color(0xFF4D7BFF)],
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF2F5BEA).withValues(alpha: 0.25),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Current value',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: onHero.withValues(alpha: 0.8),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                formatRupees(current),
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: onHero,
                  fontWeight: FontWeight.w800,
                  fontFeatures: tabular,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color:
                      (positive
                              ? const Color(0xFF34D399)
                              : const Color(0xFFFF8A8A))
                          .withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      positive ? Icons.trending_up : Icons.trending_down,
                      size: 16,
                      color: onHero,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${formatRupees(pnl, showPlus: true)}  ${formatPercent(percentOf(pnl, invested))}',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: onHero,
                        fontWeight: FontWeight.w700,
                        fontFeatures: tabular,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Divider(color: onHero.withValues(alpha: 0.2)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _heroMetric(
                      context,
                      'Invested',
                      formatRupees(invested),
                    ),
                  ),
                  Expanded(
                    child: _heroMetric(
                      context,
                      'Total P&L',
                      formatRupees(pnl, showPlus: true),
                      end: true,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _heroMetric(
    BuildContext context,
    String label,
    String value, {
    bool end = false,
  }) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: end
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: Colors.white.withValues(alpha: 0.75),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

/// The list owns only the *order* of rows. Rows update their own numbers on
/// each tick; the list re-sorts at most a few times a second (and only
/// rebuilds when the order actually changes), so 50+ ticks/sec do not
/// rebuild the whole list.
class _HoldingsList extends StatefulWidget {
  const _HoldingsList({
    required this.holdings,
    required this.sort,
    required this.feed,
  });

  final List<Holding> holdings;
  final HoldingsSort sort;
  final MarketFeed feed;

  @override
  State<_HoldingsList> createState() => _HoldingsListState();
}

class _HoldingsListState extends State<_HoldingsList> {
  static const _resortInterval = Duration(milliseconds: 300);

  late List<String> _order;
  Listenable? _prices;
  Timer? _resortTimer;

  @override
  void initState() {
    super.initState();
    _order = sortHoldings(widget.holdings, widget.sort, widget.feed);
    _subscribe();
  }

  @override
  void didUpdateWidget(_HoldingsList old) {
    super.didUpdateWidget(old);
    _order = sortHoldings(widget.holdings, widget.sort, widget.feed);
    _subscribe();
  }

  void _subscribe() {
    _prices?.removeListener(_onTick);
    _prices = null;
    // Symbol order never depends on price, so no need to listen.
    if (widget.sort == HoldingsSort.symbol) return;
    _prices = Listenable.merge([
      for (final h in widget.holdings) widget.feed.watch(h.symbol),
    ])..addListener(_onTick);
  }

  void _onTick() {
    _resortTimer ??= Timer(_resortInterval, () {
      _resortTimer = null;
      if (!mounted) return;
      final next = sortHoldings(widget.holdings, widget.sort, widget.feed);
      if (!_sameOrder(next, _order)) setState(() => _order = next);
    });
  }

  static bool _sameOrder(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  void dispose() {
    _prices?.removeListener(_onTick);
    _resortTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bySymbol = {for (final h in widget.holdings) h.symbol: h};
    final surface = Theme.of(context).colorScheme.surface;
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      itemCount: _order.length,
      itemBuilder: (context, i) {
        final h = bySymbol[_order[i]]!;
        final radius = BorderRadius.vertical(
          top: i == 0 ? const Radius.circular(18) : Radius.zero,
          bottom: i == _order.length - 1
              ? const Radius.circular(18)
              : Radius.zero,
        );
        return Material(
          key: ValueKey(h.symbol),
          color: surface,
          shape: RoundedRectangleBorder(borderRadius: radius),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              if (i > 0) const Divider(indent: 66),
              _HoldingRow(holding: h, feed: widget.feed),
            ],
          ),
        );
      },
    );
  }
}

class _HoldingRow extends StatelessWidget {
  const _HoldingRow({required this.holding, required this.feed});

  final Holding holding;
  final MarketFeed feed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    const tabular = [FontFeature.tabularFigures()];
    return InkWell(
      onTap: () => openOrderTicket(
        context,
        symbol: holding.symbol,
        side: OrderSide.sell,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          children: [
            StockAvatar(holding.symbol),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    holding.symbol,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${groupIndian(holding.quantity)} × avg ${formatRupees(holding.avgPricePaise)}',
                    style: muted?.copyWith(fontFeatures: tabular),
                  ),
                  Text(
                    'Invested ${formatRupees(holding.investedPaise)}',
                    style: muted?.copyWith(fontFeatures: tabular),
                  ),
                ],
              ),
            ),
            FlashOnTick(
              quote: feed.watch(holding.symbol),
              builder: (context, Quote q) {
                final pnl = holding.pnlPaise(q.ltpPaise);
                final color = TradeColors.of(context)
                    .forValue(pnl, theme.colorScheme.onSurfaceVariant);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'LTP ${formatRupees(q.ltpPaise)}',
                      style: muted?.copyWith(fontFeatures: tabular),
                    ),
                    Text(
                      formatRupees(holding.currentValuePaise(q.ltpPaise)),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontFeatures: tabular,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${formatRupees(pnl, showPlus: true)} (${formatPercent(holding.pnlPercent(q.ltpPaise))})',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: color,
                        fontFeatures: tabular,
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
