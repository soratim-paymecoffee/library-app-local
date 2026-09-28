import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mock_supabase_http_client/mock_supabase_http_client.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:library_management_app/screens/admin/active_loans_screen.dart';
import 'package:library_management_app/services/settings_service.dart';
import 'package:library_management_app/widgets/shimmer_loading.dart';

import '../helpers/supabase_test_setup.dart';

/// Pumps a bounded number of frames instead of [WidgetTester.pumpAndSettle].
///
/// This screen shows a `Shimmer.fromColors` skeleton while loading, and the
/// `shimmer` package's `AnimationController` calls `..repeat()` internally —
/// it animates forever and never becomes idle. That means `pumpAndSettle()`
/// can hang/time out any time a shimmer is on screen, even though the
/// mocked Supabase call it's waiting on resolves almost instantly. Pumping
/// a fixed number of frames gives pending futures time to complete without
/// ever trying to wait for the shimmer animation to "settle".
Future<void> _pumpUntilIdle(WidgetTester tester) async {
  for (var i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  late MockSupabaseHttpClient mockHttpClient;

  setUpAll(() async {
    mockHttpClient = await initMockSupabase();
  });

  tearDown(() {
    mockHttpClient.reset();
    SettingsService.clearCache();
  });

  tearDownAll(() {
    mockHttpClient.close();
  });

  testWidgets('admin can approve a pending renewal request', (tester) async {
    await seedLibrarySettings(mockHttpClient);

    await Supabase.instance.client.from('books').insert({
      'id': 'book-1',
      'title': 'The Green Guide Book',
      'cover_url': null,
      'price': 35.0,
      'total_copies': 3,
    });

    await Supabase.instance.client.from('profiles').insert({
      'id': 'user-1',
      'full_name': 'Rak',
      'student_id': 'S12345',
      'phone': '012345678',
      'email': 'rak@example.com',
    });

    await Supabase.instance.client.from('loans').insert({
      'id': 'loan-1',
      'due_date': DateTime.now()
          .add(const Duration(days: 2))
          .toUtc()
          .toIso8601String(),
      'borrow_date': DateTime.now()
          .subtract(const Duration(days: 5))
          .toUtc()
          .toIso8601String(),
      'purpose': 'Research',
      'status': 'borrowed',
      'book_id': 'book-1',
      'user_id': 'user-1',
      'fine_paid': false,
      'renewed': false,
      'renewal_requested': true,
      'books': {
        'title': 'The Green Guide Book',
        'cover_url': null,
        'price': 35.0,
        'total_copies': 3,
      },
      'profiles': {
        'full_name': 'Rak',
        'student_id': 'S12345',
        'phone': '012345678',
        'email': 'rak@example.com',
      },
    });

    await tester.pumpWidget(const MaterialApp(home: ActiveLoansScreen()));
    await _pumpUntilIdle(tester);

    expect(find.textContaining('Renewals'), findsWidgets);
    await tester.tap(find.textContaining('Renewals').first);
    await _pumpUntilIdle(tester);

    expect(find.textContaining('Requested by'), findsOneWidget);
    expect(find.text('Approve'), findsOneWidget);
    expect(find.text('Deny'), findsOneWidget);

    await tester.tap(find.text('Approve'));
    await _pumpUntilIdle(tester);

    debugPrint('AFTER APPROVE'); find.byType(SnackBar).evaluate().forEach((e) => debugPrint('SNACKBAR: ')); expect(find.text('Requested by Rak'), findsNothing);
    expect(find.text('Renewals'), findsOneWidget);
    expect(find.textContaining('Renewal approved'), findsOneWidget);
  });
}


