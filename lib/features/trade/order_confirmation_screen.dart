import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../core/money.dart';
import '../../widgets/trade_colors.dart';
import '../../home_shell.dart';
import 'portfolio_store.dart';

class OrderConfirmationScreen extends StatelessWidget {
  const OrderConfirmationScreen({super.key, required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final theme = Theme.of(context);
    final isBuy = order.side == OrderSide.buy;
    final realized = order.realizedPnlPaise;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Order executed'),
        automaticallyImplyLeading: false,
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Icon(
            Icons.check_circle,
            size: 72,
            color: TradeColors.of(context).gain,
          ),
          const SizedBox(height: 16),
          Text(
            '${isBuy ? 'Bought' : 'Sold'} ${order.quantity} ${order.symbol}',
            style: theme.textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            'at ${formatRupees(order.pricePaise)} per share',
            style: theme.textTheme.bodyLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _row(context, 'Order value', formatRupees(order.valuePaise)),
                  if (realized != null)
                    _row(
                      context,
                      'Realized P&L',
                      formatRupees(realized, showPlus: true),
                      color: TradeColors.of(context)
                          .forValue(realized, theme.colorScheme.onSurface),
                    ),
                  _row(
                    context,
                    'Balance now',
                    formatRupees(scope.portfolio.balancePaise),
                  ),
                  _row(context, 'Order ID', order.id),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () {
              scope.tabIndex.value = HomeTab.holdings.index;
              Navigator.of(context).popUntil((r) => r.isFirst);
            },
            child: const Text('View holdings'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    String label,
    String value, {
    Color? color,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        Text(
          value,
          style: TextStyle(color: color, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}
