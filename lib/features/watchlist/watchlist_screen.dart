import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/quote_row.dart';
import '../trade/order_ticket_screen.dart';
import '../trade/portfolio_store.dart';
import 'stock_picker_sheet.dart';
import 'watchlist_store.dart';

class WatchlistScreen extends StatelessWidget {
  const WatchlistScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).watchlists;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final selected = store.selected;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Watchlists'),
            actions: [
              IconButton(
                tooltip: 'New watchlist',
                icon: const Icon(Icons.playlist_add),
                onPressed: () => _createWatchlist(context, store),
              ),
              if (selected != null)
                PopupMenuButton<String>(
                  tooltip: 'Watchlist options',
                  onSelected: (v) => v == 'rename'
                      ? _renameWatchlist(context, store, selected)
                      : _deleteWatchlist(context, store, selected),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'rename', child: Text('Rename')),
                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
            ],
            bottom: store.lists.isEmpty
                ? null
                : PreferredSize(
                    preferredSize: const Size.fromHeight(52),
                    child: _WatchlistTabs(
                      store: store,
                      selectedId: selected?.id,
                    ),
                  ),
          ),
          floatingActionButton: selected == null
              ? null
              : FloatingActionButton.extended(
                  onPressed: () => _addStocks(context, store, selected),
                  icon: const Icon(Icons.add),
                  label: const Text('Add stocks'),
                ),
          body: selected == null
              ? EmptyState(
                  icon: Icons.list_alt,
                  title: 'No watchlists yet',
                  message: 'Create a watchlist to track live prices.',
                  action: FilledButton.icon(
                    onPressed: () => _createWatchlist(context, store),
                    icon: const Icon(Icons.add),
                    label: const Text('Create watchlist'),
                  ),
                )
              : _WatchlistBody(store: store, watchlist: selected),
        );
      },
    );
  }

  Future<void> _addStocks(
    BuildContext context,
    WatchlistStore store,
    Watchlist list,
  ) async {
    final picked = await showStockPicker(
      context,
      alreadyAdded: list.symbols.toSet(),
    );
    if (picked != null && picked.isNotEmpty) store.addSymbols(list.id, picked);
  }

  Future<void> _createWatchlist(
    BuildContext context,
    WatchlistStore store,
  ) async {
    final name = await _askName(
      context,
      store,
      title: 'New watchlist',
      action: 'Create',
    );
    if (name != null) store.create(name);
  }

  Future<void> _renameWatchlist(
    BuildContext context,
    WatchlistStore store,
    Watchlist list,
  ) async {
    final name = await _askName(
      context,
      store,
      title: 'Rename watchlist',
      action: 'Save',
      initial: list.name,
      ignoreId: list.id,
    );
    if (name != null) store.rename(list.id, name);
  }

  Future<void> _deleteWatchlist(
    BuildContext context,
    WatchlistStore store,
    Watchlist list,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete "${list.name}"?'),
        content: const Text('The watchlist and its stocks will be removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) store.delete(list.id);
  }

  Future<String?> _askName(
    BuildContext context,
    WatchlistStore store, {
    required String title,
    required String action,
    String initial = '',
    String? ignoreId,
  }) {
    return showDialog<String>(
      context: context,
      builder: (context) => _NameDialog(
        title: title,
        action: action,
        initial: initial,
        validate: (v) => store.validateName(v, ignoreId: ignoreId),
      ),
    );
  }
}

class _WatchlistTabs extends StatelessWidget {
  const _WatchlistTabs({required this.store, required this.selectedId});

  final WatchlistStore store;
  final String? selectedId;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        children: [
          for (final w in store.lists)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text('${w.name} (${w.symbols.length})'),
                selected: w.id == selectedId,
                onSelected: (_) => store.select(w.id),
              ),
            ),
        ],
      ),
    );
  }
}

class _WatchlistBody extends StatelessWidget {
  const _WatchlistBody({required this.store, required this.watchlist});

  final WatchlistStore store;
  final Watchlist watchlist;

  @override
  Widget build(BuildContext context) {
    if (watchlist.symbols.isEmpty) {
      return const EmptyState(
        icon: Icons.bookmark_add_outlined,
        title: 'This watchlist is empty',
        message: 'Tap "Add stocks" to pick from the 10 available stocks.',
      );
    }
    final count = watchlist.symbols.length;
    final scheme = Theme.of(context).colorScheme;
    return ReorderableListView.builder(
      buildDefaultDragHandles: false,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
      itemCount: count,
      proxyDecorator: (child, _, _) => Material(
        elevation: 6,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
      // newIndex is already adjusted for the removed item.
      onReorderItem: (oldIndex, newIndex) =>
          store.reorder(watchlist.id, oldIndex, newIndex),
      itemBuilder: (context, index) {
        final symbol = watchlist.symbols[index];
        final radius = BorderRadius.vertical(
          top: index == 0 ? const Radius.circular(18) : Radius.zero,
          bottom: index == count - 1 ? const Radius.circular(18) : Radius.zero,
        );
        // The key is the symbol, so after a reorder each row keeps its own
        // feed subscription and never shows another stock's ticks.
        return Dismissible(
          key: ValueKey('${watchlist.id}/$symbol'),
          direction: DismissDirection.endToStart,
          background: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            decoration: BoxDecoration(
              color: scheme.errorContainer,
              borderRadius: radius,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Remove',
                  style: TextStyle(
                    color: scheme.onErrorContainer,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.delete_outline, color: scheme.onErrorContainer),
              ],
            ),
          ),
          onDismissed: (_) {
            store.removeSymbol(watchlist.id, symbol);
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text('$symbol removed from ${watchlist.name}'),
                  action: SnackBarAction(
                    label: 'Undo',
                    onPressed: () {
                      store.addSymbols(watchlist.id, [symbol]);
                      final restored = store.lists.firstWhere(
                        (w) => w.id == watchlist.id,
                      );
                      store.reorder(
                        watchlist.id,
                        restored.symbols.length - 1,
                        index,
                      );
                    },
                  ),
                ),
              );
          },
          child: Material(
            color: scheme.surface,
            shape: RoundedRectangleBorder(borderRadius: radius),
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (index > 0) const Divider(indent: 66),
                QuoteRow(
                  symbol: symbol,
                  onTap: () => openOrderTicket(
                    context,
                    symbol: symbol,
                    side: OrderSide.buy,
                  ),
                  trailing: ReorderableDragStartListener(
                    index: index,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 8, 6, 8),
                      child: Icon(Icons.drag_indicator, color: scheme.outline),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({
    required this.title,
    required this.action,
    required this.initial,
    required this.validate,
  });

  final String title;
  final String action;
  final String initial;
  final String? Function(String) validate;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final error = widget.validate(_controller.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop(context, _controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: WatchlistStore.maxNameLength,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(labelText: 'Name', errorText: _error),
        onChanged: (_) => _error == null ? null : setState(() => _error = null),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: Text(widget.action)),
      ],
    );
  }
}
