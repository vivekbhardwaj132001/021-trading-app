import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../market/quote.dart';
import 'trade_colors.dart';

/// Listens to one symbol's quote and rebuilds only its own subtree, flashing
/// green or red behind it on every up/down tick.
///
/// Wrapped in a [RepaintBoundary] so a flashing cell never repaints its
/// neighbours.
class FlashOnTick extends StatefulWidget {
  const FlashOnTick({
    super.key,
    required this.quote,
    required this.builder,
    this.borderRadius = const BorderRadius.all(Radius.circular(6)),
    this.padding = const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
  });

  final ValueListenable<Quote> quote;
  final Widget Function(BuildContext context, Quote quote) builder;
  final BorderRadius borderRadius;
  final EdgeInsets padding;

  @override
  State<FlashOnTick> createState() => _FlashOnTickState();
}

class _FlashOnTickState extends State<FlashOnTick>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flash = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
    value: 1,
  );
  late Quote _quote = widget.quote.value;

  @override
  void initState() {
    super.initState();
    widget.quote.addListener(_onTick);
  }

  @override
  void didUpdateWidget(FlashOnTick oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.quote != widget.quote) {
      // Row was re-bound to a different symbol (e.g. after a reorder):
      // switch subscription and show the new symbol's price immediately.
      oldWidget.quote.removeListener(_onTick);
      widget.quote.addListener(_onTick);
      _quote = widget.quote.value;
      _flash.value = 1;
    }
  }

  void _onTick() {
    final next = widget.quote.value;
    setState(() => _quote = next);
    if (next.direction != TickDirection.none) _flash.forward(from: 0);
  }

  @override
  void dispose() {
    widget.quote.removeListener(_onTick);
    _flash.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = TradeColors.of(context);
    final base = switch (_quote.direction) {
      TickDirection.up => colors.gain,
      TickDirection.down => colors.loss,
      TickDirection.none => Colors.transparent,
    };
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _flash,
        builder: (context, child) => DecoratedBox(
          decoration: BoxDecoration(
            color: base.withValues(alpha: 0.28 * (1 - _flash.value)),
            borderRadius: widget.borderRadius,
          ),
          child: child,
        ),
        child: Padding(
          padding: widget.padding,
          child: widget.builder(context, _quote),
        ),
      ),
    );
  }
}
