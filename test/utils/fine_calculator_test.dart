import 'package:flutter_test/flutter_test.dart';
import 'package:library_management_app/utils/fine_calculator.dart';

void main() {
  final now = DateTime(2026, 8, 30, 12, 0);

  group('FineCalculator.calculate', () {
    test('returns 0 when not overdue', () {
      final dueDate = now.add(const Duration(days: 1));
      expect(
        FineCalculator.calculate(dueDate: dueDate, finePerDay: 0.5, asOf: now),
        0,
      );
    });

    test('returns correct fine for overdue days', () {
      final dueDate = now.subtract(const Duration(days: 3));
      expect(
        FineCalculator.calculate(dueDate: dueDate, finePerDay: 0.5, asOf: now),
        1.5, // 3 days × $0.50
      );
    });

    test('caps fine at replacement price', () {
      final dueDate = now.subtract(const Duration(days: 100));
      expect(
        FineCalculator.calculate(
          dueDate: dueDate,
          finePerDay: 0.5,
          replacementPrice: 10.0,
          asOf: now,
        ),
        10.0, // capped, not 100 × 0.5 = 50
      );
    });

    test('returns 0 when finePerDay is 0', () {
      final dueDate = now.subtract(const Duration(days: 5));
      expect(
        FineCalculator.calculate(dueDate: dueDate, finePerDay: 0, asOf: now),
        0,
      );
    });

    test('returns 0 when due date is exactly now', () {
      expect(
        FineCalculator.calculate(dueDate: now, finePerDay: 0.5, asOf: now),
        0,
      );
    });
  });

  group('FineCalculator.forLostOrDamaged', () {
    test('returns replacement price', () {
      expect(FineCalculator.forLostOrDamaged(replacementPrice: 25.0), 25.0);
    });

    test('returns 0 when no price', () {
      expect(FineCalculator.forLostOrDamaged(replacementPrice: null), 0);
    });

    test('returns 0 when price is negative', () {
      expect(FineCalculator.forLostOrDamaged(replacementPrice: -5), 0);
    });
  });
}