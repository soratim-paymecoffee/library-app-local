import '../supabase_client.dart';
import '../models/loan.dart';
import 'service_exception.dart';

class LoanService {
  static Future<List<Loan>> fetchCurrentLoans(String userId) async {
    try {
      final data = await supabase
          .from('loans')
          .select('id, due_date, status, book_id, books(title, author, cover_url)')
          .eq('user_id', userId)
          .eq('status', 'borrowed')
          .order('due_date');
      return (data as List).map((row) => Loan.fromMap(row)).toList();
    } catch (e) {
      throw ServiceException('Failed to load current loans.', cause: e);
    }
  }

  static Future<List<Loan>> fetchHistoryLoans(String userId) async {
    try {
      final data = await supabase
          .from('loans')
          .select('id, borrow_date, due_date, return_date, status, book_id, books(title, author, cover_url)')
          .eq('user_id', userId)
          .eq('status', 'returned')
          .order('return_date', ascending: false);
      return (data as List).map((row) => Loan.fromMap(row)).toList();
    } catch (e) {
      throw ServiceException('Failed to load loan history.', cause: e);
    }
  }

  static Future<List<Loan>> fetchActiveLoansAdmin() async {
    try {
      final data = await supabase
          .from('loans')
          .select(
              'id, due_date, borrow_date, book_id, user_id, books(title, cover_url, price), profiles(full_name, student_id, phone, email)')
          .eq('status', 'borrowed')
          .order('due_date');
      return (data as List).map((row) => Loan.fromMap(row)).toList();
    } catch (e) {
      throw ServiceException('Failed to load active loans.', cause: e);
    }
  }

  static Future<List<Loan>> fetchRecentActivity({int? limit}) async {
    try {
      var query = supabase
          .from('loans')
          .select('id, borrow_date, return_date, status, books(title, cover_url), profiles(full_name)')
          .order('borrow_date', ascending: false);

      final data = limit != null ? await query.limit(limit) : await query;
      return (data as List).map((row) => Loan.fromMap(row)).toList();
    } catch (e) {
      throw ServiceException('Failed to load recent activity.', cause: e);
    }
  }
}