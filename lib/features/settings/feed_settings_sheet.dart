import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../market/market_feed.dart';

/// Debug controls for the mock feed: tick rate presets (including stress
/// levels) and pause/resume.
Future<void> showFeedSettings(BuildContext context) {
  final feed = AppScope.of(context).feed;
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) => ListenableBuilder(
      listenable: Listenable.merge([feed.tickRate, feed.running]),
      builder: (context, _) {
        final theme = Theme.of(context);
        final overall = feed.tickRate.value * feed.symbols.length;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Mock market feed', style: theme.textTheme.titleLarge),
                const SizedBox(height: 4),
                Text(
                  'Ticks per second, per stock. 5 and 10 are stress levels '
                  '(${(5 * feed.symbols.length).toInt()} and ${(10 * feed.symbols.length).toInt()} ticks/sec overall).',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                SegmentedButton<double>(
                  segments: [
                    for (final r in MarketFeed.presetRates)
                      ButtonSegment(
                        value: r,
                        label: Text(
                          r == r.roundToDouble() ? '${r.toInt()}' : '$r',
                        ),
                      ),
                  ],
                  selected: {feed.tickRate.value},
                  onSelectionChanged: (s) => feed.tickRate.value = s.first,
                ),
                const SizedBox(height: 12),
                Text(
                  '≈ ${overall.toStringAsFixed(overall < 10 ? 1 : 0)} ticks/sec overall',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Feed running'),
                  value: feed.running.value,
                  onChanged: (on) => on ? feed.start() : feed.stop(),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
