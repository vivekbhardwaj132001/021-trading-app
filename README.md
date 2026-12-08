# 021 Trading App — Flutter assignment

A small simulated trading app with **watchlists, live prices, a buy/sell
ticket and holdings**, powered by a mock real-time market-data feed. No
backend: everything runs on the device, and state persists locally.

Stocks: RELIANCE, TCS, INFY, HDFCBANK, ICICIBANK, SBIN, ITC, LT, BHARTIARTL, AXISBANK.

## Run

```bash
flutter pub get
flutter run
```

Built and tested with Flutter 3.47 (stable) / Dart 3.13. No extra setup,
keys or services needed. Run the tests with `flutter test`.

## Features

| Tab | What it does |
| --- | --- |
| **Watchlist** | Multiple watchlists (create / rename / delete), add stocks from a picker of the 10 stocks, drag to reorder, swipe to remove (with undo), live price, change and change % per row, empty states. Tap a row → Buy ticket pre-filled. Persists across restarts. |
| **Markets** | All 10 stocks streaming live with LTP, change, change % and a green/red flash on every up/down tick. The tune icon opens feed settings: tick rate 0.5 / 1 / 2 / 5 / 10 ticks per second **per stock** (5 = 50 ticks/s overall, 10 = 100/s), plus pause/resume. |
| **Ticket** | Buy/Sell market order. LTP and order value update live while the form is open. Inline validation: empty, zero, negative, fractional or too-large quantity; balance check for buys (re-checked on every tick); held-quantity check for sells. Fills at the LTP at the moment of submit, then shows a confirmation. |
| **Holdings** | Symbol, qty, avg cost, LTP, current value, P&L ₹ and %, all live. Summary card: invested, current value, total P&L ₹ and %. Sort by P&L (default, high → low), symbol, or current value; the P&L sort keeps reordering as prices move. Tap a row → Sell ticket pre-filled. |
| **Orders** | Wallet balance (starts at ₹10,00,000) and the order history with realized P&L on sells. Reset button for a fresh demo account. |

## Design

- Calm neutral surfaces, so green/red carry the meaning. Tabular figures
  keep digits from jittering on ticks. Light and dark themes (`lib/theme`).
- Company logos for each stock (bundled in `assets/logos`, see its README
  for sources; trademarks belong to their owners). A two-letter badge is
  the fallback.
- Markets header: live market breadth (up vs down) and the top gainer/loser.
- Holdings hero card with current value and total P&L.
- Order ticket: Buy/Sell toggle, −/+ steppers, quick-quantity chips
  (1, 5, 10, 25, 50, Max / All), and a submit bar that stays above the keyboard.
- App icon: 021 Trade's candlestick mark on a dark background.

## Architecture

```
lib/
  main.dart                 bootstraps storage, feed and stores
  app_scope.dart            InheritedWidget handing services to the tree
  home_shell.dart           bottom navigation (IndexedStack keeps tab state)
  core/
    money.dart              paise-based money, ₹ formatting (lakh/crore grouping)
    storage.dart            KeyValueStore: SharedPreferences + in-memory for tests
  market/
    stock.dart              the 10 instruments and their reference prices
    quote.dart              immutable price snapshot (LTP, change, tick direction)
    market_feed.dart        mock real-time feed: the single source of prices
  features/
    watchlist/              WatchlistStore + screen + stock picker
    markets/                live market overview
    trade/                  PortfolioStore (wallet, holdings, orders), ticket, confirmation
    holdings/               live portfolio with sorting and summary
    orders/                 wallet + order history
    settings/               feed debug sheet (tick rate, pause)
  widgets/                  FlashOnTick, QuoteRow, StockAvatar, ChangePill, empty state
  theme/                    app theme (light + dark)
```

State is held in small `ChangeNotifier` stores (`WatchlistStore`,
`PortfolioStore`) plus the `MarketFeed`. They are plain Dart classes, so they
are unit-tested without widgets. No state-management package is needed for
an app this size; the only runtime dependency is `shared_preferences`.

### Real-time prices under load

- **One feed, one source.** `MarketFeed` owns a `ValueNotifier<Quote>` per
  symbol. Every screen (markets, watchlists, ticket, holdings, picker) reads
  from it, so the same stock shows the same price everywhere, e.g. in two
  watchlists at once.
- **Only the changed cell rebuilds.** A tick notifies just that symbol's
  notifier. Rows build their static parts once; only the small price block
  (`FlashOnTick`) listens and rebuilds, inside a `RepaintBoundary`, so a
  flashing cell does not repaint its neighbours.
- **Realistic random walk.** One periodic timer fires `rate × 10` times a
  second and moves one random stock by up to ±0.12%, on the NSE tick size
  (₹0.05), bounded to ±20% of the previous close.
- **Rows stay bound to the right stock.** Watchlist rows are keyed by symbol
  and subscribe by symbol, so after a drag-reorder a row never shows another
  stock's ticks. A removed stock's row is disposed and unsubscribes.
- **Holdings sorting under load.** Rows update on every tick, but the list
  itself only re-sorts at most every 300 ms, and calls `setState` only if
  the order actually changed. At 50–100 ticks/s the list is not rebuilt on
  every tick, yet a row crossing from loss to gain still moves into place.
- **Never stale.** The feed keeps running while you are on other tabs, and
  rows read the current value when they are rebuilt, so prices are current
  when you come back.

### Money and decimals

All amounts are **integers in paise** (₹1 = 100 paise). Prices, order values
(`qty × LTP`), wallet balance, invested amounts and P&L are exact integer
arithmetic, so there is no floating-point drift. Doubles are produced only
to *display* percentages.

The average price is derived from the total invested amount, not stored, so
repeated buys never accumulate rounding error. On a partial sell, the cost
basis released is `invested × soldQty / heldQty` (rounded to the paisa). The
final sell releases whatever cost is left, so invested, realized P&L and
balance always reconcile to the paisa (covered by tests).

### Edge cases handled

- Quantity: empty, `0`, negative, fractional (`1.5`), thousands separators,
  non-numeric, and more than 1,00,000 shares per order are all rejected inline.
- Buy blocked when `qty × LTP` exceeds the balance. This is re-evaluated on
  every tick, so a price move can block or unblock the button while the form
  is open.
- Sell blocked when the stock is not held, or for more than the quantity held.
- A sell down to zero removes the holding.
- Watchlist names: empty, too long, and duplicate (case-insensitive) names
  are rejected; unknown or duplicate symbols are ignored.
- Corrupt or unreadable saved data falls back to defaults instead of crashing.
- Empty states for watchlists, holdings and orders.

## Tests

`flutter test` runs 28 tests:

- `money_test`: formatting (lakh grouping, signs), no drift, rounding.
- `market_feed_test`: a tick notifies only its symbol; prices stay on tick
  size and inside the band; tick rate (5/s per stock = 50/s) and pause.
- `portfolio_test`: fill at the price at submit time, average-price math,
  balance and holdings checks, partial/full sell reconciliation, persistence,
  corrupt data, summary = sum of rows with all 10 stocks held.
- `watchlist_test`: CRUD, validation, reorder/remove, persistence.
- `order_ticket_test` (widget): inline validation and an end-to-end buy.

## Notes

- Orders are market orders that fill instantly at the LTP; no order book,
  limit orders or market hours are simulated.
- Data is stored with `shared_preferences` as JSON under versioned keys
  (`watchlists.v1`, `portfolio.v1`).
