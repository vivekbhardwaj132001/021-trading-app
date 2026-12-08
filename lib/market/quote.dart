import '../core/money.dart';

enum TickDirection { none, up, down }

/// An immutable snapshot of one instrument's price.
class Quote {
  const Quote({
    required this.symbol,
    required this.ltpPaise,
    required this.prevClosePaise,
    this.direction = TickDirection.none,
    this.sequence = 0,
  });

  final String symbol;
  final int ltpPaise;
  final int prevClosePaise;

  /// Direction of the most recent tick, used for the green/red flash.
  final TickDirection direction;

  /// Monotonic per-symbol tick counter. Lets widgets tell a fresh tick from
  /// a rebuild even when the price did not change.
  final int sequence;

  int get changePaise => ltpPaise - prevClosePaise;
  double get changePercent => percentOf(changePaise, prevClosePaise);

  Quote next(int newLtpPaise) => Quote(
        symbol: symbol,
        ltpPaise: newLtpPaise,
        prevClosePaise: prevClosePaise,
        direction: newLtpPaise > ltpPaise
            ? TickDirection.up
            : newLtpPaise < ltpPaise
                ? TickDirection.down
                : TickDirection.none,
        sequence: sequence + 1,
      );
}
