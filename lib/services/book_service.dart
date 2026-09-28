import '../supabase_client.dart';
import '../models/book.dart';
import 'settings_service.dart';
import 'service_exception.dart';

class BookService {
  static Future<List<Book>> fetchAllBooks() async {
    try {
      final data = await supabase
          .from('books_with_availability')
          .select()
          .order('created_at', ascending: false);
      return (data as List).map((b) => Book.fromMap(b)).toList();
    } catch (e) {
      throw ServiceException('Failed to load books.', cause: e);
    }
  }

  static Future<Book> fetchBookById(String id) async {
    try {
      final data = await supabase
          .from('books_with_availability')
          .select()
          .eq('id', id)
          .single();
      return Book.fromMap(data);
    } catch (e) {
      throw ServiceException('Failed to load book details.', cause: e);
    }
  }

  static Future<void> deleteBook(String id, {String? coverUrl}) async {
    try {
      await supabase.from('books').delete().eq('id', id);
      if (coverUrl != null) {
        await deleteCoverImage(coverUrl);
      }
    } catch (e) {
      throw ServiceException('Failed to delete book.', cause: e);
    }
  }

  static Future<void> saveBook({
    String? existingId,
    required Map<String, dynamic> data,
  }) async {
    try {
      if (existingId != null) {
        await supabase.from('books').update(data).eq('id', existingId);
      } else {
        await supabase.from('books').insert(data);
      }
    } catch (e) {
      throw ServiceException('Failed to save book.', cause: e);
    }
  }

  static Future<Map<String, dynamic>?> checkActiveLoan(
    String bookId,
    String userId,
  ) async {
    try {
      final data = await supabase
          .from('loans')
          .select('id, status')
          .eq('book_id', bookId)
          .eq('user_id', userId)
          .inFilter('status', ['borrowed', 'pending_return'])
          .maybeSingle();
      return data;
    } catch (e) {
      throw ServiceException('Failed to check loan status.', cause: e);
    }
  }

  static Future<Map<String, dynamic>> borrowBook({
    required String bookId,
    required String userId,
    String? purpose,
  }) async {
    try {
      final loanDays = await SettingsService.loanDurationDays();
      final dueDate = DateTime.now().add(Duration(days: loanDays));
      final response = await supabase
          .from('loans')
          .insert({
            'book_id': bookId,
            'user_id': userId,
            'due_date': dueDate.toUtc().toIso8601String(),
            'status': 'borrowed',
            'purpose': purpose,
          })
          .select('id')
          .single();

      return {'id': response['id'], 'due_date': dueDate};
    } catch (e) {
      throw ServiceException('Failed to borrow book.', cause: e);
    }
  }

  static Future<void> markAsReturning(String loanId) async {
    try {
      await supabase.from('loans').update({'status': 'pending_return'})
          .eq('id', loanId);
    } catch (e) {
      throw ServiceException('Failed to mark book as returning.', cause: e);
    }
  }

  static Future<void> confirmReturn(String loanId) async {
    try {
      await supabase.from('loans').update({
            'status': 'returned',
            'return_date': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', loanId);
    } catch (e) {
      throw ServiceException('Failed to confirm return.', cause: e);
    }
  }

  static Future<List<String>> fetchActiveBorrowerNames(String bookId) async {
    try {
      final data = await supabase
          .from('loans')
          .select('profiles(full_name)')
          .eq('book_id', bookId)
          .inFilter('status', ['borrowed', 'pending_return']);

      return (data as List)
          .map((row) => row['profiles']?['full_name'] as String? ?? 'Unknown')
          .toList();
    } catch (e) {
      throw ServiceException('Failed to load borrower names.', cause: e);
    }
  }

  static Future<int> get maxBooksPerUser => SettingsService.maxBooksPerUser();

  static Future<int> countUserActiveLoans(String userId) async {
    try {
      final data = await supabase
          .from('loans')
          .select('id')
          .eq('user_id', userId)
          .inFilter('status', ['borrowed', 'pending_return']);
      return (data as List).length;
    } catch (e) {
      throw ServiceException('Failed to count active loans.', cause: e);
    }
  }

  /// Student-side: requests a renewal, but doesn't extend the due date yet —
  /// waits for admin approval.
  static Future<void> requestRenewal(String loanId) async {
    try {
      await supabase.from('loans').update({'renewal_requested': true})
          .eq('id', loanId);
    } catch (e) {
      throw ServiceException('Failed to request renewal.', cause: e);
    }
  }

  /// Admin-side: approves a renewal request, extends the due date, and
  /// marks the loan as renewed. Also stamps `renewed_at` so the student's
  /// once-a-month renewal quota can be enforced across all their loans.
  static Future<DateTime> approveRenewal(
    String loanId,
    DateTime currentDueDate,
  ) async {
    try {
      final extensionDays = await SettingsService.renewalExtensionDays();
      final newDueDate = currentDueDate.add(Duration(days: extensionDays));
      final nowUtc = DateTime.now().toUtc().toIso8601String();
      await supabase.from('loans').update({
            'due_date': newDueDate.toUtc().toIso8601String(),
            'renewed': true,
            'renewal_requested': false,
            'renewed_at': nowUtc,
          })
          .eq('id', loanId);
      return newDueDate;
    } catch (e) {
      throw ServiceException('Failed to approve renewal.', cause: e);
    }
  }

  /// Admin-side: denies a renewal request. Due date stays the same, and
  /// the student can still request again later (since 'renewed' stays false).
  static Future<void> denyRenewal(String loanId) async {
    try {
      await supabase.from('loans').update({'renewal_requested': false})
          .eq('id', loanId);
    } catch (e) {
      throw ServiceException('Failed to deny renewal.', cause: e);
    }
  }

  /// Returns the most recent `renewed_at` timestamp across all of this
  /// student's loans, or null if they've never had a renewal approved.
  /// Used to enforce "one renewal per student per rolling 30 days."
  static Future<DateTime?> lastRenewalDate(String userId) async {
    try {
      final data = await supabase
          .from('loans')
          .select('renewed_at')
          .eq('user_id', userId)
          .not('renewed_at', 'is', null)
          .order('renewed_at', ascending: false)
          .limit(1)
          .maybeSingle();
      if (data == null || data['renewed_at'] == null) return null;
      return DateTime.parse(data['renewed_at']).toLocal();
    } catch (e) {
      throw ServiceException('Failed to check renewal history.', cause: e);
    }
  }

  /// Extracts the storage filename from a Supabase public URL
  static String? _extractStorageFileName(String? url) {
    if (url == null || url.isEmpty) return null;
    try {
      final uri = Uri.parse(url);
      return uri.pathSegments.last;
    } catch (_) {
      return null;
    }
  }

  static Future<void> deleteCoverImage(String? coverUrl) async {
    final fileName = _extractStorageFileName(coverUrl);
    if (fileName == null) return;
    try {
      await supabase.storage.from('book-covers').remove([fileName]);
    } catch (_) {
      // Non-critical if this fails (e.g. file already gone) — don't block the main action
    }
  }

  static Future<void> markLostOrDamaged({
    required String loanId,
    required String bookId,
    required int currentTotalCopies,
    required String reason,
  }) async {
    try {
      await supabase.from('loans').update({
            'status': reason,
            'return_date': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', loanId);

      final newTotal = (currentTotalCopies - 1).clamp(0, currentTotalCopies);
      await supabase
          .from('books')
          .update({'total_copies': newTotal})
          .eq('id', bookId);
    } catch (e) {
      throw ServiceException('Failed to mark book as $reason.', cause: e);
    }
  }

  static Future<void> resolveIssue(String loanId) async {
    try {
      await supabase.from('loans').update({'status': 'resolved'})
          .eq('id', loanId);
    } catch (e) {
      throw ServiceException('Failed to resolve issue.', cause: e);
    }
  }

  /// Marks an overdue loan's outstanding fine as paid.
  static Future<void> markFinePaid(String loanId) async {
    try {
      await supabase.from('loans').update({'fine_paid': true}).eq('id', loanId);
    } catch (e) {
      throw ServiceException('Failed to mark fine as paid.', cause: e);
    }
  }

  static Future<void> deleteLoan(String loanId) async {
    try {
      await supabase.from('loans').delete().eq('id', loanId);
    } catch (e) {
      throw ServiceException('Failed to delete loan.', cause: e);
    }
  }
}


