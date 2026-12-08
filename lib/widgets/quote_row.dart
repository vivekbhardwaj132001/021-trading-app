import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../core/money.dart';
import '../market/quote.dart';
import '../market/stock.dart';
import 'flash_on_tick.dart';
import 'trade_colors.dart';

/// One dense market row: symbol and name on the left, live LTP with flash,
/// change and change % on the right.
///
/// Only the price block listens to the feed, so the static parts of the row
/// are built once.
class QuoteRow extends StatelessWidget {
  const QuoteRow({super.key, required this.symbol, this.onTap, this.leading, this.trailing});

  final String symbol;
  final VoidCallback? onTap;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final feed = AppScope.of(context).feed;
    final theme = Theme.of(context);
    final stock = kStocksBySymbol[symbol]!;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 8)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(symbol, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(
                    stock.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            FlashOnTick(
              quote: feed.watch(symbol),
              builder: (context, q) => LivePriceColumn(quote: q),
            ),
            if (trailing != null) ...[const SizedBox(width: 4), trailing!],
          ],
        ),
      ),
    );
  }
}

/// LTP over "change (change %)", right aligned with tabular figures so
/// digits do not jitter as prices tick.
class LivePriceColumn extends StatelessWidget {
  const LivePriceColumn({super.key, required this.quote});

  final Quote quote;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = TradeColors.of(context).forValue(quote.changePaise, theme.colorScheme.onSurfaceVariant);
    const tabular = [FontFeature.tabularFigures()];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          formatRupees(quote.ltpPaise),
          style: theme.textTheme.titleSmall?.copyWith(fontFeatures: tabular, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 2),
        Text(
          '${formatRupees(quote.changePaise, showPlus: true, symbol: false)} '
          '(${formatPercent(quote.changePercent)})',
          style: theme.textTheme.bodySmall?.copyWith(color: color, fontFeatures: tabular),
        ),
      ],
    );
  }
}
