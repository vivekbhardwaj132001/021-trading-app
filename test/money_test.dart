import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/money.dart';

void main() {
  test('formats rupees with Indian grouping', () {
    expect(formatRupees(0), '₹0.00');
    expect(formatRupees(5), '₹0.05');
    expect(formatRupees(128540), '₹1,285.40');
    expect(formatRupees(100000000), '₹10,00,000.00');
    expect(formatRupees(123456789), '₹12,34,567.89');
    expect(formatRupees(-2550, showPlus: true), '-₹25.50');
    expect(formatRupees(2550, showPlus: true), '+₹25.50');
  });

  test('no floating point drift in money math', () {
    // 0.1 + 0.2 style problems cannot happen with paise.
    const price = 10; // ₹0.10
    var total = 0;
    for (var i = 0; i < 1000; i++) {
      total += price;
    }
    expect(total, 10000);
    expect(formatRupees(total), '₹100.00');
  });

  test('percent and rounding helpers', () {
    expect(formatPercent(percentOf(150, 10000)), '+1.50%');
    expect(formatPercent(percentOf(-1, 3)), '-33.33%');
    expect(percentOf(5, 0), 0);
    expect(divRound(10, 4), 3);
    expect(divRound(-10, 4), -3);
    expect(divRound(9, 4), 2);
  });
}
