import 'package:flutter_test/flutter_test.dart';
import 'package:library_management_app/utils/fine_calculator.dart';
import 'package:library_management_app/services/currency_service.dart';

// The default `flutter create` counter-app smoke test lived here. It tried
// to pump the real app widget tree, which needs Supabase.initialize() and
// native notification platform channels that aren't available in the test
// sandbox — and it tested a counter that doesn't exist in this app.
//
// Real logic tests live in test/utils/fine_calculator_test.dart and
// test/services/currency_service_test.dart. This file is kept as a basic
// sanity check that the app's core utilities are reachable and correct.
void main() {
  test('FineCalculator and CurrencyService are wired up correctly', () {
    final dueDate = DateTime(2026, 1, 1);
    final asOf = DateTime(2026, 1, 5);

    final fine = FineCalculator.calculate(
      dueDate: dueDate,
      finePerDay: 0.5,
      replacementPrice: 35,
      asOf: asOf,
    );
    expect(fine, 2.0);

    expect(CurrencyService.formatAmount(5, 'USD'), r'$5.00');
  });
}