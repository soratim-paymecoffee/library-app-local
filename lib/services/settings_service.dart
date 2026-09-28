import '../supabase_client.dart';
import 'service_exception.dart';

class SettingsService {
  static Map<String, String>? _cache;
  static DateTime? _cacheTime;

  /// Cache is valid for 5 minutes. After that, the next read
  /// triggers a fresh fetch so admin changes propagate to students.
  static const _cacheDuration = Duration(minutes: 5);

  static bool get _isCacheValid =>
      _cache != null &&
      _cacheTime != null &&
      DateTime.now().difference(_cacheTime!) < _cacheDuration;

  static Future<Map<String, String>> _loadAll() async {
    if (_isCacheValid) return _cache!;
    try {
      final data = await supabase.from('library_settings').select('key, value');
      final map = <String, String>{};
      for (final row in (data as List)) {
        map[row['key']] = row['value'];
      }
      _cache = map;
      _cacheTime = DateTime.now();
      return map;
    } catch (e) {
      // If we have stale cached data, return that rather than crashing
      if (_cache != null) return _cache!;
      throw ServiceException('Failed to load library settings.', cause: e);
    }
  }

  static void clearCache() {
    _cache = null;
    _cacheTime = null;
  }

  static Future<int> loanDurationDays() async {
    final settings = await _loadAll();
    return int.tryParse(settings['loan_duration_days'] ?? '7') ?? 7;
  }

  static Future<int> renewalExtensionDays() async {
    final settings = await _loadAll();
    return int.tryParse(settings['renewal_extension_days'] ?? '7') ?? 7;
  }

  static Future<double> finePerDay() async {
    final settings = await _loadAll();
    return double.tryParse(settings['fine_per_day'] ?? '0.5') ?? 0.5;
  }

  static Future<int> maxBooksPerUser() async {
    final settings = await _loadAll();
    return int.tryParse(settings['max_books_per_user'] ?? '3') ?? 3;
  }

  static Future<Map<String, String>> fetchAllForAdmin() async {
    clearCache(); // always get fresh data for the settings screen itself
    return _loadAll();
  }

  static Future<void> updateSetting(String key, String value) async {
    try {
      await supabase.from('library_settings').update({'value': value}).eq('key', key);
      clearCache();
    } catch (e) {
      throw ServiceException('Failed to update setting "$key".', cause: e);
    }
  }
}