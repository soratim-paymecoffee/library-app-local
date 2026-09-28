import 'package:flutter_test/flutter_test.dart';
import 'package:library_management_app/utils/date_utils.dart';

void main() {
  group('AppDateUtils', () {
    test('formatDate formats date correctly', () {
      expect(AppDateUtils.formatDate(DateTime(2026, 8, 30, 12, 0, 0)), '2026-08-30');
    });

    test('formatDateString formats ISO string correctly', () {
      expect(AppDateUtils.formatDateString('2026-08-30T12:00:00Z'), '2026-08-30');
    });

    test('isOverdue returns true for past dates', () {
      final past = DateTime.now().subtract(const Duration(days: 1));
      expect(AppDateUtils.isOverdue(past), isTrue);
    });

    test('isOverdue returns false for future dates', () {
      final future = DateTime.now().add(const Duration(days: 1));
      expect(AppDateUtils.isOverdue(future), isFalse);
    });
  });
}
