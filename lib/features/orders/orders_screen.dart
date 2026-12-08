import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../core/money.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/trade_colors.dart';
import '../trade/portfolio_store.dart';

/// Wallet balance and the persisted order history.
class OrdersScreen extends StatelessWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final portfolio = AppScope.of(context).portfolio;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Wallet & orders'),
        actions: [
          IconButton(
            tooltip: 'Reset demo account',
            icon: const Icon(Icons.restart_alt),
            onPressed: () => _confirmReset(context, portfolio),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: portfolio,
        builder: (context, _) {
          final orders = portfolio.orders;
          return Column(
            children: [
              Card(
                margin: const EdgeInsets.all(12),
                child: ListTile(
                  leading: const Icon(Icons.account_balance_wallet_outlined),
                  title: const Text('Available balance'),
                  trailing: Text(formatRupees(portfolio.balancePaise), style: theme.textTheme.titleMedium),
                ),
              ),
              Expanded(
                child: orders.isEmpty
                    ? const EmptyState(
                        icon: Icons.receipt_long_outlined,
                        title: 'No orders yet',
                        message: 'Executed buy and sell orders will be listed here.',
                      )
                    : ListView.separated(
                        itemCount: orders.length,
                        separatorBuilder: (_, _) => const Divider(height: 1, indent: 16),
                        itemBuilder: (context, i) => _OrderTile(order: orders[i]),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmReset(BuildContext context, PortfolioStore portfolio) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset demo account?'),
        content: Text('Balance goes back to ${formatRupees(PortfolioStore.startingBalancePaise)} '
            'and all holdings and orders are cleared. Watchlists are kept.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Reset')),
        ],
      ),
    );
    if (ok == true) portfolio.reset();
  }
}

class _OrderTile extends StatelessWidget {
  const _OrderTile({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = TradeColors.of(context);
    final isBuy = order.side == OrderSide.buy;
    final t = order.time;
    String two(int v) => v.toString().padLeft(2, '0');
    final when = '${two(t.day)}/${two(t.month)} ${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
    final realized = order.realizedPnlPaise;
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: (isBuy ? colors.gain : colors.loss).withValues(alpha: 0.15),
        child: Text(isBuy ? 'B' : 'S', style: TextStyle(color: isBuy ? colors.gain : colors.loss)),
      ),
      title: Text('${isBuy ? 'Buy' : 'Sell'} ${order.quantity} ${order.symbol}'),
      subtitle: Text('@ ${formatRupees(order.pricePaise)} · $when'),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(formatRupees(order.valuePaise), style: theme.textTheme.titleSmall),
          if (realized != null)
            Text(formatRupees(realized, showPlus: true),
                style: theme.textTheme.bodySmall?.copyWith(color: colors.forValue(realized, theme.colorScheme.onSurfaceVariant))),
        ],
      ),
    );
  }
}
