import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/app_scope.dart';
import 'package:trading_app/core/money.dart';
import 'package:trading_app/core/storage.dart';
import 'package:trading_app/features/trade/order_ticket_screen.dart';
import 'package:trading_app/features/trade/portfolio_store.dart';
import 'package:trading_app/features/watchlist/watchlist_store.dart';
import 'package:trading_app/market/market_feed.dart';

void main() {
  testWidgets('ticket validates input and executes a buy', (tester) async {
    final storage = MemoryStore();
    final feed = MarketFeed(random: Random(2));
    final portfolio = PortfolioStore(storage, feed)..load();
    await tester.pumpWidget(
      AppScope(
        feed: feed,
        watchlists: WatchlistStore(storage)..load(),
        portfolio: portfolio,
        tabIndex: ValueNotifier(0),
        child: const MaterialApp(home: OrderTicketScreen(symbol: 'ITC')),
      ),
    );

    final field = find.byType(TextField);
    final submit = find.widgetWithText(FilledButton, 'Buy ITC');
    FilledButton button() => tester.widget<FilledButton>(submit);

    await tester.enterText(field, '1.5');
    await tester.pump();
    expect(
      find.text('Quantity must be a whole number of shares'),
      findsOneWidget,
    );
    expect(button().onPressed, isNull);

    await tester.enterText(field, '0');
    await tester.pump();
    expect(button().onPressed, isNull);

    await tester.enterText(field, '10');
    await tester.pump();
    // A live price change updates the projected order value on screen.
    feed.tick('ITC');
    await tester.pump();
    expect(
      find.text(formatRupees(10 * feed.quote('ITC').ltpPaise)),
      findsWidgets,
    );
    expect(button().onPressed, isNotNull);

    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Bought 10 ITC'), findsOneWidget);
    expect(portfolio.holdingFor('ITC')!.quantity, 10);
    feed.dispose();
  });
}
