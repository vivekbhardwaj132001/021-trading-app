import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../market/stock.dart';
import '../../widgets/quote_row.dart';
import '../settings/feed_settings_sheet.dart';
import '../trade/order_ticket_screen.dart';
import '../trade/portfolio_store.dart';

/// Market overview: all 10 stocks streaming live.
///
/// The list itself is built once; each row's price block subscribes to its
/// own symbol, so a tick repaints exactly one cell.
class MarketsScreen extends StatelessWidget {
  const MarketsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final feed = AppScope.of(context).feed;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Markets'),
        actions: [
          ListenableBuilder(
            listenable: Listenable.merge([feed.tickRate, feed.running]),
            builder: (context, _) => Center(
              child: Text(
                feed.running.value ? '${_fmtRate(feed.tickRate.value)}/s per stock' : 'Paused',
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Feed settings',
            icon: const Icon(Icons.tune),
            onPressed: () => showFeedSettings(context),
          ),
        ],
      ),
      body: ListView.separated(
        itemCount: kStocks.length,
        separatorBuilder: (_, _) => const Divider(height: 1, indent: 16),
        itemBuilder: (context, i) {
          final symbol = kStocks[i].symbol;
          return QuoteRow(
            key: ValueKey(symbol),
            symbol: symbol,
            onTap: () => openOrderTicket(context, symbol: symbol, side: OrderSide.buy),
          );
        },
      ),
    );
  }
}

String _fmtRate(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();
