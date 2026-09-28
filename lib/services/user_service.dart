import '../supabase_client.dart';
import 'service_exception.dart';

class UserService {
  static Future<Map<String, dynamic>> getCurrentProfile() async {
    try {
      final userId = supabase.auth.currentUser?.id;
      if (userId == null) return {'role': 'member', 'full_name': '', 'major': null};

      final data = await supabase
          .from('profiles')
          .select('role, full_name, major')
          .eq('id', userId)
          .single();

      return {
        'role': data['role'] ?? 'member',
        'full_name': data['full_name'] ?? '',
        'major': data['major'],
      };
    } catch (e) {
      throw ServiceException('Failed to load user profile.', cause: e);
    }
  }
}