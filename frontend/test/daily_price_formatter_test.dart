import 'package:flutter_test/flutter_test.dart';
import 'package:pinjamin/formatters/daily_price_formatter.dart';

void main() {
  test('formats whole and fractional daily prices without floating point', () {
    expect(formatDailyPrice('50000.00'), 'Rp 50.000');
    expect(formatDailyPrice('25500.50'), 'Rp 25.500,50');
    expect(formatDailyPrice('1000.05'), 'Rp 1.000,05');
    expect(formatDailyPrice('12.3400'), 'Rp 12,3400');
  });

  test('formats zero without a redundant fractional part', () {
    expect(formatDailyPrice('0'), 'Rp 0');
    expect(formatDailyPrice('0.00'), 'Rp 0');
  });

  test('returns invalid input unchanged', () {
    for (final value in ['1,000.00', '-1.00', '1.', 'NaN', '']) {
      expect(formatDailyPrice(value), value);
    }
  });
}
