/// Single source of truth for how a loan's fine is calculated.
///
/// Kept as pure static functions (no Supabase, no BuildContext) so it can be
/// unit tested directly and reused by every screen that needs to estimate or
/// display a fine, instead of each screen reimplementing the math and
/// silently drifting out of sync.
class FineCalculator {
  /// Fine for an overdue borrowed/pending-return loan, clamped so it never
  /// exceeds the book's replacement price.
  ///
  /// Returns 0 if [dueDate] is not in the past (relative to [asOf], which
  /// defaults to now — pass an explicit value in tests for determinism).
  static double calculate({
    required DateTime dueDate,
    required double finePerDay,
    double? replacementPrice,
    DateTime? asOf,
  }) {
    final now = asOf ?? DateTime.now();
    if (!dueDate.isBefore(now)) return 0;
    if (finePerDay <= 0) return 0;

    final daysOverdue = now.difference(dueDate).inDays;
    final rawFine = daysOverdue * finePerDay;

    if (replacementPrice != null && replacementPrice > 0) {
      return rawFine.clamp(0, replacementPrice);
    }
    return rawFine < 0 ? 0 : rawFine;
  }

  /// Amount due for a loan already marked lost/damaged: the full
  /// replacement price, regardless of due date.
  static double forLostOrDamaged({double? replacementPrice}) {
    return replacementPrice != null && replacementPrice > 0
        ? replacementPrice
        : 0;
  }
}