import 'package:flutter/material.dart';

import '../core/money.dart';
import 'trade_colors.dart';

/// Percentage change on a tinted pill: green up, red down, grey flat.
class ChangePill extends StatelessWidget {
  const ChangePill({super.key, required this.percent, this.sign = 0});

  final double percent;

  /// Sign used for the colour. Pass the exact paise change so a tiny move
  /// that rounds to 0.00% is still coloured correctly.
  final int sign;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = TradeColors.of(context)
        .forValue(sign, theme.colorScheme.onSurfaceVariant);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        formatPercent(percent),
        style: theme.textTheme.labelMedium?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
