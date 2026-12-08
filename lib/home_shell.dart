import 'package:flutter/material.dart';

import 'app_scope.dart';
import 'features/holdings/holdings_screen.dart';
import 'features/markets/markets_screen.dart';
import 'features/orders/orders_screen.dart';
import 'features/watchlist/watchlist_screen.dart';

enum HomeTab { watchlist, markets, holdings, orders }

/// Bottom-navigation shell. Tabs live in an [IndexedStack] so their state
/// survives switching; rows stay subscribed to the feed, so prices are
/// current when the user comes back.
class HomeShell extends StatelessWidget {
  const HomeShell({super.key});

  @override
  Widget build(BuildContext context) {
    final tab = AppScope.of(context).tabIndex;
    return ValueListenableBuilder<int>(
      valueListenable: tab,
      builder: (context, index, _) => Scaffold(
        body: IndexedStack(
          index: index,
          children: const [
            WatchlistScreen(),
            MarketsScreen(),
            HoldingsScreen(),
            OrdersScreen(),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (i) => tab.value = i,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.bookmarks_outlined),
              selectedIcon: Icon(Icons.bookmarks),
              label: 'Watchlist',
            ),
            NavigationDestination(
              icon: Icon(Icons.show_chart),
              label: 'Markets',
            ),
            NavigationDestination(
              icon: Icon(Icons.pie_chart_outline),
              selectedIcon: Icon(Icons.pie_chart),
              label: 'Holdings',
            ),
            NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined),
              selectedIcon: Icon(Icons.receipt_long),
              label: 'Orders',
            ),
          ],
        ),
      ),
    );
  }
}
