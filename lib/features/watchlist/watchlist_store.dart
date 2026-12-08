import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/storage.dart';
import '../../market/stock.dart';

@immutable
class Watchlist {
  const Watchlist({required this.id, required this.name, required this.symbols});

  final String id;
  final String name;
  final List<String> symbols;

  Watchlist copyWith({String? name, List<String>? symbols}) => Watchlist(
        id: id,
        name: name ?? this.name,
        symbols: symbols ?? this.symbols,
      );

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'symbols': symbols};

  static Watchlist fromJson(Map<String, dynamic> json) => Watchlist(
        id: json['id'] as String,
        name: json['name'] as String,
        // Drop anything unknown so a corrupted/old save cannot crash the feed.
        symbols: [
          for (final s in (json['symbols'] as List).cast<String>())
            if (isKnownSymbol(s)) s,
        ],
      );
}

/// Owns the user's watchlists and persists every change.
class WatchlistStore extends ChangeNotifier {
  WatchlistStore(this._storage);

  static const storageKey = 'watchlists.v1';
  static const maxNameLength = 24;

  final KeyValueStore _storage;
  List<Watchlist> _lists = [];
  String? _selectedId;

  List<Watchlist> get lists => List.unmodifiable(_lists);

  Watchlist? get selected {
    if (_lists.isEmpty) return null;
    return _lists.firstWhere((w) => w.id == _selectedId, orElse: () => _lists.first);
  }

  void load() {
    final raw = _storage.read(storageKey);
    if (raw != null) {
      try {
        final json = jsonDecode(raw) as Map<String, dynamic>;
        _lists = [
          for (final w in json['lists'] as List)
            Watchlist.fromJson(w as Map<String, dynamic>),
        ];
        _selectedId = json['selected'] as String?;
      } catch (e) {
        debugPrint('Ignoring unreadable watchlists: $e');
        _lists = [];
      }
    }
    if (_lists.isEmpty) {
      _lists = [
        const Watchlist(
          id: 'default',
          name: 'My Watchlist',
          symbols: ['RELIANCE', 'TCS', 'INFY', 'HDFCBANK', 'SBIN'],
        ),
      ];
    }
    notifyListeners();
  }

  /// Validates a watchlist name; returns an error message or null.
  String? validateName(String name, {String? ignoreId}) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'Name cannot be empty';
    if (trimmed.length > maxNameLength) return 'Keep it under $maxNameLength characters';
    final clash = _lists.any(
      (w) => w.id != ignoreId && w.name.toLowerCase() == trimmed.toLowerCase(),
    );
    return clash ? 'A watchlist with this name already exists' : null;
  }

  Watchlist create(String name) {
    final list = Watchlist(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name.trim(),
      symbols: const [],
    );
    _lists = [..._lists, list];
    _selectedId = list.id;
    _commit();
    return list;
  }

  void select(String id) {
    if (_selectedId == id) return;
    _selectedId = id;
    _commit();
  }

  void rename(String id, String name) =>
      _update(id, (w) => w.copyWith(name: name.trim()));

  void delete(String id) {
    _lists = _lists.where((w) => w.id != id).toList();
    if (_selectedId == id) _selectedId = _lists.isEmpty ? null : _lists.first.id;
    _commit();
  }

  void addSymbols(String id, Iterable<String> symbols) => _update(id, (w) {
        final next = [...w.symbols];
        for (final s in symbols) {
          if (isKnownSymbol(s) && !next.contains(s)) next.add(s);
        }
        return w.copyWith(symbols: next);
      });

  void removeSymbol(String id, String symbol) => _update(
        id,
        (w) => w.copyWith(symbols: w.symbols.where((s) => s != symbol).toList()),
      );

  /// [newIndex] is the final position of the item after removal from
  /// [oldIndex] (i.e. already adjusted).
  void reorder(String id, int oldIndex, int newIndex) => _update(id, (w) {
        final next = [...w.symbols];
        final item = next.removeAt(oldIndex);
        next.insert(newIndex.clamp(0, next.length), item);
        return w.copyWith(symbols: next);
      });

  void _update(String id, Watchlist Function(Watchlist) change) {
    _lists = [for (final w in _lists) w.id == id ? change(w) : w];
    _commit();
  }

  void _commit() {
    notifyListeners();
    _storage.write(
      storageKey,
      jsonEncode({
        'selected': _selectedId,
        'lists': [for (final w in _lists) w.toJson()],
      }),
    );
  }
}
