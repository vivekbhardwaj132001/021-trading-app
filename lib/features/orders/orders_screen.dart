import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../core/money.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/stock_avatar.dart';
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
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF111827), Color(0xFF1F2A44)],
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Available balance',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: Colors.white70,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            formatRupees(portfolio.balancePaise),
                            style: theme.textTheme.headlineMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${orders.length} order${orders.length == 1 ? '' : 's'} executed',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: Colors.white60,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.account_balance_wallet_rounded,
                      color: Colors.white54,
                      size: 40,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: orders.isEmpty
                    ? const EmptyState(
                        icon: Icons.receipt_long_outlined,
                        title: 'No orders yet',
                        message:
                            'Executed buy and sell orders will be listed here.',
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        children: [
                          Card(
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              children: [
                                for (var i = 0; i < orders.length; i++) ...[
                                  if (i > 0) const Divider(indent: 72),
                                  _OrderTile(order: orders[i]),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmReset(
    BuildContext context,
    PortfolioStore portfolio,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset demo account?'),
        content: Text(
          'Balance goes back to ${formatRupees(PortfolioStore.startingBalancePaise)} '
          'and all holdings and orders are cleared. Watchlists are kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Reset'),
          ),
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
    final when =
        '${two(t.day)}/${two(t.month)} ${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
    final realized = order.realizedPnlPaise;
    return ListTile(
      leading: StockAvatar(order.symbol),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: (isBuy ? colors.gain : colors.loss).withValues(
                alpha: 0.14,
              ),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              isBuy ? 'BUY' : 'SELL',
              style: theme.textTheme.labelSmall?.copyWith(
                color: isBuy ? colors.gain : colors.loss,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              '${order.quantity} × ${order.symbol}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      subtitle: Text('@ ${formatRupees(order.pricePaise)} · $when'),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            formatRupees(order.valuePaise),
            style: theme.textTheme.titleSmall,
          ),
          if (realized != null)
            Text(
              formatRupees(realized, showPlus: true),
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.forValue(
                  realized,
                  theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
