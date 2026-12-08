import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../core/money.dart';
import '../../market/quote.dart';
import '../../market/stock.dart';
import '../../widgets/flash_on_tick.dart';
import '../../widgets/stock_avatar.dart';
import '../../widgets/trade_colors.dart';
import '../../widgets/quote_row.dart';
import 'order_confirmation_screen.dart';
import 'portfolio_store.dart';

Future<void> openOrderTicket(
  BuildContext context, {
  required String symbol,
  required OrderSide side,
}) {
  return Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => OrderTicketScreen(symbol: symbol, initialSide: side),
    ),
  );
}

/// Simulated market-order ticket. The LTP, order value and the balance /
/// holdings checks all follow the live price while the form is open; the
/// order fills at the LTP at the instant of submit.
class OrderTicketScreen extends StatefulWidget {
  const OrderTicketScreen({
    super.key,
    required this.symbol,
    this.initialSide = OrderSide.buy,
  });

  final String symbol;
  final OrderSide initialSide;

  @override
  State<OrderTicketScreen> createState() => _OrderTicketScreenState();
}

class _OrderTicketScreenState extends State<OrderTicketScreen> {
  late OrderSide _side = widget.initialSide;
  final _qty = TextEditingController();
  bool _touched = false;
  String? _submitError;

  @override
  void dispose() {
    _qty.dispose();
    super.dispose();
  }

  /// Inline validation; recomputed on every tick so a price move that
  /// pushes the order over the balance blocks submit immediately.
  ({int? qty, String? error}) _validate(Quote quote, PortfolioStore portfolio) {
    final int qty;
    try {
      qty = parseQuantity(_qty.text);
    } on FormatException catch (e) {
      return (qty: null, error: e.message);
    }
    final error = checkOrder(
      side: _side,
      quantity: qty,
      ltpPaise: quote.ltpPaise,
      balancePaise: portfolio.balancePaise,
      heldQuantity: portfolio.heldQuantity(widget.symbol),
    );
    return (qty: qty, error: error);
  }

  void _submit(PortfolioStore portfolio) {
    setState(() => _touched = true);
    final result = portfolio.placeOrder(
      symbol: widget.symbol,
      side: _side,
      quantityText: _qty.text,
    );
    if (!result.isSuccess) {
      setState(() => _submitError = result.error);
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => OrderConfirmationScreen(order: result.order!),
      ),
    );
  }

  void _setQty(int value) {
    final text = value <= 0 ? '' : '$value';
    _qty.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    setState(() => _submitError = null);
  }

  int _currentQty() => int.tryParse(_qty.text.trim()) ?? 0;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final portfolio = scope.portfolio;
    final quoteListenable = scope.feed.watch(widget.symbol);
    final stock = kStocksBySymbol[widget.symbol]!;
    final theme = Theme.of(context);
    final isBuy = _side == OrderSide.buy;
    final colors = TradeColors.of(context);
    final accent = isBuy ? colors.gain : colors.loss;

    return ListenableBuilder(
      listenable: portfolio,
      builder: (context, _) => ValueListenableBuilder<Quote>(
        valueListenable: quoteListenable,
        builder: (context, quote, _) {
          final v = _validate(quote, portfolio);
          final showError = _touched || _qty.text.isNotEmpty;
          final held = portfolio.heldQuantity(widget.symbol);
          final maxBuy = quote.ltpPaise == 0
              ? 0
              : portfolio.balancePaise ~/ quote.ltpPaise;
          final error = _submitError ?? (showError ? v.error : null);
          final canSubmit = v.error == null;
          return Scaffold(
            appBar: AppBar(title: Text(isBuy ? 'Buy' : 'Sell')),
            // The submit bar sits in the body (not bottomNavigationBar) so it
            // stays visible above the keyboard.
            body: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              StockAvatar(widget.symbol, size: 48),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      widget.symbol,
                                      style: theme.textTheme.titleMedium,
                                    ),
                                    Text(
                                      stock.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              FlashOnTick(
                                quote: quoteListenable,
                                builder: (_, q) => LivePriceColumn(quote: q),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      _SideToggle(
                        side: _side,
                        onChanged: (s) => setState(() {
                          _side = s;
                          _submitError = null;
                        }),
                      ),
                      const SizedBox(height: 20),
                      Text('Quantity', style: theme.textTheme.titleSmall),
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _StepButton(
                            icon: Icons.remove,
                            onPressed: () => _setQty(_currentQty() - 1),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _qty,
                              autofocus: true,
                              textAlign: TextAlign.center,
                              keyboardType: TextInputType.number,
                              textInputAction: TextInputAction.done,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                              decoration: InputDecoration(
                                hintText: '0',
                                errorText: error,
                                errorMaxLines: 2,
                                contentPadding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                              ),
                              onChanged: (_) =>
                                  setState(() => _submitError = null),
                              onSubmitted: (_) => canSubmit
                                  ? _submit(portfolio)
                                  : setState(() => _touched = true),
                            ),
                          ),
                          const SizedBox(width: 10),
                          _StepButton(
                            icon: Icons.add,
                            onPressed: () => _setQty(_currentQty() + 1),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final q in const [1, 5, 10, 25, 50])
                            ActionChip(
                              label: Text('$q'),
                              onPressed: () => _setQty(q),
                            ),
                          if (isBuy && maxBuy > 0)
                            ActionChip(
                              label: Text(
                                'Max ${groupIndian(maxBuy.clamp(0, kMaxOrderQuantity))}',
                              ),
                              onPressed: () =>
                                  _setQty(maxBuy.clamp(0, kMaxOrderQuantity)),
                            ),
                          if (!isBuy && held > 0)
                            ActionChip(
                              label: Text('All $held'),
                              onPressed: () => _setQty(held),
                            ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: Column(
                            children: [
                              _InfoRow(
                                'Market price (LTP)',
                                formatRupees(quote.ltpPaise),
                              ),
                              _InfoRow(
                                'Order value',
                                v.qty == null
                                    ? '—'
                                    : formatRupees(v.qty! * quote.ltpPaise),
                                emphasize: true,
                              ),
                              const Divider(),
                              _InfoRow(
                                'Available balance',
                                formatRupees(portfolio.balancePaise),
                              ),
                              _InfoRow(
                                isBuy ? 'Max you can buy' : 'Quantity held',
                                isBuy ? groupIndian(maxBuy) : '$held',
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Icon(
                            Icons.info_outline,
                            size: 16,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Market order: fills instantly at the live price when you tap ${isBuy ? 'Buy' : 'Sell'}.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                _SubmitBar(
                  label: isBuy
                      ? 'Buy ${widget.symbol}'
                      : 'Sell ${widget.symbol}',
                  value: v.qty == null ? null : v.qty! * quote.ltpPaise,
                  color: accent,
                  onPressed: canSubmit ? () => _submit(portfolio) : null,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SideToggle extends StatelessWidget {
  const _SideToggle({required this.side, required this.onChanged});

  final OrderSide side;
  final ValueChanged<OrderSide> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = TradeColors.of(context);
    Widget option(OrderSide s, String label, Color color) {
      final selected = s == side;
      return Expanded(
        child: GestureDetector(
          onTap: () => onChanged(s),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: selected ? color : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: theme.textTheme.titleSmall?.copyWith(
                color: selected
                    ? Colors.white
                    : theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          option(OrderSide.buy, 'BUY', colors.gain),
          option(OrderSide.sell, 'SELL', colors.loss),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 56,
    height: 56,
    child: IconButton.filledTonal(
      onPressed: onPressed,
      icon: Icon(icon),
      style: IconButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
  );
}

class _SubmitBar extends StatelessWidget {
  const _SubmitBar({
    required this.label,
    required this.value,
    required this.color,
    required this.onPressed,
  });

  final String label;
  final int? value;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          top: BorderSide(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Order value',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    value == null ? '—' : formatRupees(value!),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              width: 170,
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: color),
                onPressed: onPressed,
                child: Text(label, overflow: TextOverflow.ellipsis),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value, {this.emphasize = false});

  final String label;
  final String value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style =
        (emphasize ? theme.textTheme.titleMedium : theme.textTheme.bodyMedium)
            ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
          Text(value, style: style),
        ],
      ),
    );
  }
}
