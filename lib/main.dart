import 'package:flutter/material.dart';

import 'app_scope.dart';
import 'core/storage.dart';
import 'features/trade/portfolio_store.dart';
import 'features/watchlist/watchlist_store.dart';
import 'home_shell.dart';
import 'market/market_feed.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = await SharedPrefsStore.open();

  final feed = MarketFeed()..start();
  final watchlists = WatchlistStore(storage)..load();
  final portfolio = PortfolioStore(storage, feed)..load();

  runApp(TradingApp(feed: feed, watchlists: watchlists, portfolio: portfolio));
}

class TradingApp extends StatefulWidget {
  const TradingApp({super.key, required this.feed, required this.watchlists, required this.portfolio});

  final MarketFeed feed;
  final WatchlistStore watchlists;
  final PortfolioStore portfolio;

  @override
  State<TradingApp> createState() => _TradingAppState();
}

class _TradingAppState extends State<TradingApp> {
  final _tab = ValueNotifier(0);

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF1E6FD9);
    return AppScope(
      feed: widget.feed,
      watchlists: widget.watchlists,
      portfolio: widget.portfolio,
      tabIndex: _tab,
      child: MaterialApp(
        title: '021 Trade',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: seed, useMaterial3: true),
        darkTheme: ThemeData(colorSchemeSeed: seed, brightness: Brightness.dark, useMaterial3: true),
        home: const HomeShell(),
      ),
    );
  }
}
