import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../market/stock.dart';
import '../../widgets/flash_on_tick.dart';
import '../../widgets/quote_row.dart';

/// Multi-select picker over the 10 available stocks. Returns the newly
/// selected symbols in the order they were ticked, or null if dismissed.
Future<List<String>?> showStockPicker(
  BuildContext context, {
  required Set<String> alreadyAdded,
}) {
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _StockPicker(alreadyAdded: alreadyAdded),
  );
}

class _StockPicker extends StatefulWidget {
  const _StockPicker({required this.alreadyAdded});

  final Set<String> alreadyAdded;

  @override
  State<_StockPicker> createState() => _StockPickerState();
}

class _StockPickerState extends State<_StockPicker> {
  final List<String> _picked = [];

  @override
  Widget build(BuildContext context) {
    final feed = AppScope.of(context).feed;
    final remaining = kStocks.length - widget.alreadyAdded.length;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (context, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Add stocks',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                FilledButton(
                  onPressed: _picked.isEmpty
                      ? null
                      : () => Navigator.pop(context, _picked),
                  child: Text(
                    _picked.isEmpty ? 'Add' : 'Add ${_picked.length}',
                  ),
                ),
              ],
            ),
          ),
          if (remaining == 0)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('All 10 stocks are already in this watchlist.'),
            ),
          Expanded(
            child: ListView(
              controller: scroll,
              children: [
                for (final stock in kStocks)
                  _PickerTile(
                    stock: stock,
                    added: widget.alreadyAdded.contains(stock.symbol),
                    picked: _picked.contains(stock.symbol),
                    price: FlashOnTick(
                      quote: feed.watch(stock.symbol),
                      builder: (_, q) => LivePriceColumn(quote: q),
                    ),
                    onChanged: (v) => setState(() {
                      v
                          ? _picked.add(stock.symbol)
                          : _picked.remove(stock.symbol);
                    }),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    required this.stock,
    required this.added,
    required this.picked,
    required this.price,
    required this.onChanged,
  });

  final Stock stock;
  final bool added;
  final bool picked;
  final Widget price;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return CheckboxListTile(
      value: added || picked,
      onChanged: added ? null : (v) => onChanged(v ?? false),
      controlAffinity: ListTileControlAffinity.leading,
      title: Text(stock.symbol),
      subtitle: Text(
        added ? 'Already added' : stock.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      secondary: price,
    );
  }
}
