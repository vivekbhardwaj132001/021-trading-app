import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../core/money.dart';
import '../market/quote.dart';
import '../market/stock.dart';
import 'change_pill.dart';
import 'flash_on_tick.dart';
import 'stock_avatar.dart';
import 'trade_colors.dart';

/// One dense market row: logo, symbol and name on the left; live LTP with
/// flash, absolute change and a % pill on the right.
///
/// Only the price block listens to the feed, so the static parts of the row
/// are built once.
class QuoteRow extends StatelessWidget {
  const QuoteRow({super.key, required this.symbol, this.onTap, this.trailing});

  final String symbol;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final feed = AppScope.of(context).feed;
    final theme = Theme.of(context);
    final stock = kStocksBySymbol[symbol]!;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.fromLTRB(14, 12, trailing == null ? 14 : 4, 12),
        child: Row(
          children: [
            StockAvatar(symbol),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(symbol, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 2),
                  Text(
                    stock.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            FlashOnTick(
              quote: feed.watch(symbol),
              builder: (context, q) => LivePriceColumn(quote: q),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

/// LTP over "change  [change % pill]", right aligned with tabular figures
/// so digits do not jitter as prices tick.
class LivePriceColumn extends StatelessWidget {
  const LivePriceColumn({super.key, required this.quote});

  final Quote quote;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = TradeColors.of(context)
        .forValue(quote.changePaise, theme.colorScheme.onSurfaceVariant);
    const tabular = [FontFeature.tabularFigures()];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          formatRupees(quote.ltpPaise),
          style: theme.textTheme.titleSmall?.copyWith(
            fontFeatures: tabular,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              formatRupees(quote.changePaise, showPlus: true, symbol: false),
              style: theme.textTheme.labelMedium?.copyWith(
                color: color,
                fontFeatures: tabular,
              ),
            ),
            const SizedBox(width: 6),
            ChangePill(percent: quote.changePercent, sign: quote.changePaise),
          ],
        ),
      ],
    );
  }
}

/// White rounded container that groups list rows, like a settings section.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.child,
    this.margin = const EdgeInsets.fromLTRB(16, 4, 16, 16),
  });

  final Widget child;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) => Padding(
    padding: margin,
    child: Card(clipBehavior: Clip.antiAlias, child: child),
  );
}
