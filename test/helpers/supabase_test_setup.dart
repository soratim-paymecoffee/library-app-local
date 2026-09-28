import 'package:flutter_test/flutter_test.dart';
import 'package:mock_supabase_http_client/mock_supabase_http_client.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:library_management_app/services/settings_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Initializes Supabase once for a whole test file, backed by
/// [MockSupabaseHttpClient] instead of a real network connection.
///
/// Call this from a top-level `setUpAll` in your widget test file — do
/// NOT call it more than once per test file, Supabase.initialize() only
/// allows one initialization per isolate.
Future<MockSupabaseHttpClient> initMockSupabase() async {
  TestWidgetsFlutterBinding.ensureInitialized();

  SharedPreferences.setMockInitialValues({});

  final mockHttpClient = MockSupabaseHttpClient();

  await Supabase.initialize(
    url: 'https://mock.supabase.co', // fake — never actually contacted
    publishableKey: 'fake-anon-key',
    httpClient: mockHttpClient,
  );

  return mockHttpClient;
}

/// Seeds the `library_settings` rows the app's SettingsService reads
/// (fine per day, renewal extension days, etc). Call this before each
/// test that touches a screen using SettingsService.
Future<void> seedLibrarySettings(
  MockSupabaseHttpClient client, {
  String finePerDay = '0.5',
  String renewalExtensionDays = '7',
  String loanDurationDays = '7',
  String maxBooksPerUser = '3',
}) async {
  await Supabase.instance.client.from('library_settings').insert([
    {'key': 'fine_per_day', 'value': finePerDay},
    {'key': 'renewal_extension_days', 'value': renewalExtensionDays},
    {'key': 'loan_duration_days', 'value': loanDurationDays},
    {'key': 'max_books_per_user', 'value': maxBooksPerUser},
  ]);

  // SettingsService caches results in a static field for 5 minutes so
  // admin changes don't require a full reload in the real app — but that
  // cache persists across tests in the same file unless we clear it.
  SettingsService.clearCache();
}