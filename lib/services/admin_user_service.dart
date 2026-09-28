import 'package:supabase_flutter/supabase_flutter.dart';
import '../supabase_client.dart';
import 'service_exception.dart';

class AdminUserService {
  /// Creates a new user account WITHOUT affecting the currently logged-in
  /// admin's session. Uses a temporary, separate Supabase client instance.
  static Future<void> createUser({
    required String email,
    required String password,
    required String fullName,
    required String phone,
    required String role, // 'member' or 'staff'
    String? studentId,
  }) async {
    final tempClient = SupabaseClient(
      supabaseUrl,
      supabaseAnonKey,
      authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit),
    );

    try {
      final response = await tempClient.auth.signUp(
        email: email,
        password: password,
        data: {'full_name': fullName, 'phone': phone, 'student_id': studentId},
      );

      if (response.user == null) {
        throw const ServiceException('Account creation failed.');
      }

      // Update the role (trigger sets it to 'member' by default)
      if (role != 'member') {
        await tempClient
            .from('profiles')
            .update({'role': role})
            .eq('id', response.user!.id);
      }
    } catch (e) {
      if (e is ServiceException) rethrow;
      throw ServiceException('Failed to create user account.', cause: e);
    } finally {
      await tempClient.dispose();
    }
  }
}
