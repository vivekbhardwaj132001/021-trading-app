import 'package:flutter/widgets.dart';

import 'features/trade/portfolio_store.dart';
import 'features/watchlist/watchlist_store.dart';
import 'market/market_feed.dart';

/// Hands the long-lived services to the widget tree.
///
/// The services themselves are listenable; this widget never changes, so it
/// does not trigger rebuilds on its own.
class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.feed,
    required this.watchlists,
    required this.portfolio,
    required this.tabIndex,
    required super.child,
  });

  final MarketFeed feed;
  final WatchlistStore watchlists;
  final PortfolioStore portfolio;

  /// Selected bottom-navigation tab, so deep screens can jump to a tab.
  final ValueNotifier<int> tabIndex;

  static AppScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope missing above $context');
    return scope!;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) => false;
}
