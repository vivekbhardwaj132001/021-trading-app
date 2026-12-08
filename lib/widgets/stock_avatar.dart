import 'package:flutter/material.dart';

/// Company logo for a stock, bundled under `assets/logos/<SYMBOL>.png`.
/// Falls back to a coloured two-letter badge if a logo is missing.
class StockAvatar extends StatelessWidget {
  const StockAvatar(this.symbol, {super.key, this.size = 40});

  final String symbol;
  final double size;

  /// Logos that are full-bleed artwork (own background) rather than a
  /// symbol on transparent background.
  static const _fullBleed = {'RELIANCE'};

  static const _palette = [
    Color(0xFF2F5BEA),
    Color(0xFF0E9F6E),
    Color(0xFFE8590C),
    Color(0xFF7048E8),
    Color(0xFFD6336C),
    Color(0xFF1098AD),
    Color(0xFF5C940D),
    Color(0xFFC2255C),
    Color(0xFF364FC7),
    Color(0xFFE67700),
  ];

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.28);
    final fullBleed = _fullBleed.contains(symbol);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: radius,
        border: Border.all(
          color: Theme.of(context).colorScheme.outlineVariant
              .withValues(alpha: 0.6),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      padding: fullBleed ? EdgeInsets.zero : EdgeInsets.all(size * 0.14),
      child: Image.asset(
        'assets/logos/$symbol.png',
        fit: fullBleed ? BoxFit.cover : BoxFit.contain,
        filterQuality: FilterQuality.medium,
        errorBuilder: (context, _, _) => _fallback(),
      ),
    );
  }

  Widget _fallback() {
    final color =
        _palette[symbol.codeUnits.fold<int>(0, (a, c) => a * 31 + c).abs() %
            _palette.length];
    return Center(
      child: Text(
        symbol.substring(0, 2),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w800,
          fontSize: size * 0.32,
        ),
      ),
    );
  }
}
