import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../core/money.dart';
import '../../market/quote.dart';
import '../../market/stock.dart';
import '../../widgets/flash_on_tick.dart';
import '../../widgets/quote_row.dart';
import 'order_confirmation_screen.dart';
import 'portfolio_store.dart';

Future<void> openOrderTicket(BuildContext context, {required String symbol, required OrderSide side}) {
  return Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => OrderTicketScreen(symbol: symbol, initialSide: side)),
  );
}

/// Simulated market-order ticket. The LTP, order value and the balance /
/// holdings checks all follow the live price while the form is open; the
/// order fills at the LTP at the instant of submit.
class OrderTicketScreen extends StatefulWidget {
  const OrderTicketScreen({super.key, required this.symbol, this.initialSide = OrderSide.buy});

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
      MaterialPageRoute(builder: (_) => OrderConfirmationScreen(order: result.order!)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final portfolio = scope.portfolio;
    final quoteListenable = scope.feed.watch(widget.symbol);
    final stock = kStocksBySymbol[widget.symbol]!;
    final theme = Theme.of(context);
    final isBuy = _side == OrderSide.buy;
    final accent = isBuy ? const Color(0xFF1E6FD9) : const Color(0xFFE0692B);

    return Scaffold(
      appBar: AppBar(title: Text('${isBuy ? 'Buy' : 'Sell'} ${widget.symbol}')),
      body: ListenableBuilder(
        listenable: portfolio,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(widget.symbol, style: theme.textTheme.titleLarge),
                          Text(stock.name, style: theme.textTheme.bodySmall),
                          const SizedBox(height: 4),
                          Text('Market order · fills at LTP', style: theme.textTheme.labelSmall),
                        ],
                      ),
                    ),
                    FlashOnTick(quote: quoteListenable, builder: (_, q) => LivePriceColumn(quote: q)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            SegmentedButton<OrderSide>(
              segments: const [
                ButtonSegment(value: OrderSide.buy, label: Text('Buy'), icon: Icon(Icons.arrow_upward)),
                ButtonSegment(value: OrderSide.sell, label: Text('Sell'), icon: Icon(Icons.arrow_downward)),
              ],
              selected: {_side},
              onSelectionChanged: (s) => setState(() {
                _side = s.first;
                _submitError = null;
              }),
            ),
            const SizedBox(height: 16),
            ValueListenableBuilder<Quote>(
              valueListenable: quoteListenable,
              builder: (context, quote, _) {
                final v = _validate(quote, portfolio);
                final showError = _touched || _qty.text.isNotEmpty;
                final held = portfolio.heldQuantity(widget.symbol);
                final maxBuy = quote.ltpPaise == 0 ? 0 : portfolio.balancePaise ~/ quote.ltpPaise;
                final error = _submitError ?? (showError ? v.error : null);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _qty,
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      decoration: InputDecoration(
                        labelText: 'Quantity (shares)',
                        border: const OutlineInputBorder(),
                        errorText: error,
                        errorMaxLines: 2,
                        helperText: isBuy ? 'Max affordable: ${groupIndian(maxBuy)}' : 'Held: $held',
                      ),
                      onChanged: (_) => setState(() => _submitError = null),
                      onSubmitted: (_) => v.error == null ? _submit(portfolio) : setState(() => _touched = true),
                    ),
                    const SizedBox(height: 16),
                    _InfoRow('LTP', formatRupees(quote.ltpPaise)),
                    _InfoRow(
                      'Order value',
                      v.qty == null ? '—' : formatRupees(v.qty! * quote.ltpPaise),
                      emphasize: true,
                    ),
                    _InfoRow('Available balance', formatRupees(portfolio.balancePaise)),
                    if (!isBuy) _InfoRow('Quantity held', '$held'),
                    const SizedBox(height: 24),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        minimumSize: const Size.fromHeight(52),
                      ),
                      onPressed: v.error == null ? () => _submit(portfolio) : null,
                      child: Text(isBuy ? 'Buy at market' : 'Sell at market'),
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

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value, {this.emphasize = false});

  final String label;
  final String value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = (emphasize ? theme.textTheme.titleMedium : theme.textTheme.bodyMedium)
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
