import 'package:flutter/material.dart';

/// Gain/loss colours that read well in both light and dark themes.
class TradeColors {
  const TradeColors(this.gain, this.loss);

  final Color gain;
  final Color loss;

  static TradeColors of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? const TradeColors(Color(0xFF4CC38A), Color(0xFFFF6B6B))
          : const TradeColors(Color(0xFF0F9D58), Color(0xFFD93025));

  Color forValue(num value, Color neutral) =>
      value > 0 ? gain : (value < 0 ? loss : neutral);
}
