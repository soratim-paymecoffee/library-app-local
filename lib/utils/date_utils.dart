class AppDateUtils {
  /// Formats a DateTime as "2026-07-31"
  static String formatDate(DateTime date) {
    return date.toLocal().toString().split(' ')[0];
  }

  /// Formats a date string from Supabase (parses then formats)
  static String formatDateString(String isoString) {
    return formatDate(DateTime.parse(isoString));
  }

  static bool isOverdue(DateTime dueDate) {
    return dueDate.isBefore(DateTime.now());
  }

  static int daysOverdue(DateTime dueDate) {
    if (!isOverdue(dueDate)) return 0;
    return DateTime.now().difference(dueDate).inDays;
  }

  static int daysUntilDue(DateTime dueDate) {
    if (isOverdue(dueDate)) return 0;
    return dueDate.difference(DateTime.now()).inDays;
  }

  /// "3 days overdue" / "Overdue today" / "Due in 5 days" / "Due today"
  static String dueLabel(DateTime dueDate) {
    if (isOverdue(dueDate)) {
      final days = daysOverdue(dueDate);
      return days == 0 ? 'Overdue today' : '$days day${days > 1 ? 's' : ''} overdue';
    } else {
      final days = daysUntilDue(dueDate);
      return days == 0 ? 'Due today' : 'Due in $days day${days > 1 ? 's' : ''}';
    }
  }
}