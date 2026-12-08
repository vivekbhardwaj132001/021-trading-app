/// Money is stored as whole paise (1 rupee = 100 paise) in `int`s.
///
/// Using integers end to end means `qty × price`, averages and P&L never
/// suffer from binary floating-point drift. Doubles are only produced at the
/// very edge, for displaying percentages.
library;

const int paisePerRupee = 100;

/// Formats [paise] as Indian rupees with lakh/crore grouping,
/// e.g. `123456789` → `₹12,34,567.89`.
///
/// When [showPlus] is true a leading `+` is added for positive values, which
/// is handy for change and P&L columns.
String formatRupees(int paise, {bool showPlus = false, bool symbol = true}) {
  final negative = paise < 0;
  final abs = paise.abs();
  final rupees = abs ~/ paisePerRupee;
  final fraction = (abs % paisePerRupee).toString().padLeft(2, '0');
  final sign = negative ? '-' : (showPlus && paise > 0 ? '+' : '');
  return '$sign${symbol ? '₹' : ''}${groupIndian(rupees)}.$fraction';
}

/// Groups an integer the Indian way: last three digits, then pairs.
String groupIndian(int value) {
  final digits = value.toString();
  if (digits.length <= 3) return digits;
  final last3 = digits.substring(digits.length - 3);
  var rest = digits.substring(0, digits.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) parts.insert(0, rest);
  return '${parts.join(',')},$last3';
}

/// Percentage of [part] relative to [base], for display only.
/// Returns 0 when [base] is 0 so callers never show NaN/Infinity.
double percentOf(int part, int base) => base == 0 ? 0 : part * 100 / base;

/// Formats a percentage with two decimals and an explicit sign.
String formatPercent(double value) {
  final rounded = (value * 100).round() / 100;
  final sign = rounded > 0 ? '+' : '';
  return '$sign${rounded.toStringAsFixed(2)}%';
}

/// Integer division rounded half away from zero, used when splitting
/// invested amounts on partial sells.
int divRound(int numerator, int denominator) {
  assert(denominator != 0);
  final q = numerator ~/ denominator;
  final r = numerator.remainder(denominator);
  if (r.abs() * 2 >= denominator.abs()) {
    return q + ((numerator < 0) != (denominator < 0) ? -1 : 1);
  }
  return q;
}
