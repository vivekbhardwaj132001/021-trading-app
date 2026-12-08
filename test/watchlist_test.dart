import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/storage.dart';
import 'package:trading_app/features/watchlist/watchlist_store.dart';

void main() {
  late MemoryStore storage;
  late WatchlistStore store;

  setUp(() {
    storage = MemoryStore();
    store = WatchlistStore(storage)..load();
  });

  test('starts with a default watchlist', () {
    expect(store.lists, hasLength(1));
    expect(store.selected!.symbols, isNotEmpty);
  });

  test('create, rename, delete and name validation', () {
    final w = store.create('Banks');
    expect(store.selected!.id, w.id);
    expect(
      store.validateName('banks'),
      isNotNull,
      reason: 'duplicate names are rejected',
    );
    expect(store.validateName('   '), isNotNull);
    store.rename(w.id, 'PSU Banks');
    expect(store.lists.last.name, 'PSU Banks');
    store.delete(w.id);
    expect(store.lists.any((l) => l.id == w.id), isFalse);
  });

  test('add ignores duplicates and unknown symbols; reorder and remove', () {
    final w = store.create('Mine');
    store.addSymbols(w.id, ['TCS', 'INFY', 'TCS', 'NOPE', 'ITC']);
    expect(store.selected!.symbols, ['TCS', 'INFY', 'ITC']);
    store.reorder(w.id, 0, 2);
    expect(store.selected!.symbols, ['INFY', 'ITC', 'TCS']);
    store.removeSymbol(w.id, 'ITC');
    expect(store.selected!.symbols, ['INFY', 'TCS']);
  });

  test('everything persists across restarts', () {
    final w = store.create('Restart');
    store.addSymbols(w.id, ['LT', 'SBIN']);
    store.reorder(w.id, 1, 0);
    final reloaded = WatchlistStore(storage)..load();
    expect(reloaded.selected!.name, 'Restart');
    expect(reloaded.selected!.symbols, ['SBIN', 'LT']);
  });
}
