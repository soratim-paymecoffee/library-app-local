import 'package:flutter_test/flutter_test.dart';
import 'package:library_management_app/services/currency_service.dart';

void main() {
  group('CurrencyService', () {
    test('formats USD correctly', () {
      expect(CurrencyService.formatAmount(10.50, 'USD'), '\$10.50');
      expect(CurrencyService.formatAmount(0, 'USD'), '\$0.00');
    });

    test('formats KHR correctly', () {
      expect(CurrencyService.formatAmount(20000, 'KHR'), '20000 ៛');
    });

    test('defaults to USD for unknown currency', () {
      expect(CurrencyService.formatAmount(5.00, 'UNKNOWN'), '\$5.00');
    });

    test('handles negative amounts correctly', () {
      expect(CurrencyService.formatAmount(-10.50, 'USD'), '-\$10.50');
      expect(CurrencyService.formatAmount(-20000, 'KHR'), '-20000 ៛');
    });
  });
}