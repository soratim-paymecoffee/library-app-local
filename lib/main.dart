import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'supabase_client.dart';
import 'screens/auth/login_screen.dart';
import 'screens/main_nav_screen.dart';
import 'theme/app_theme.dart';
import 'package:app_links/app_links.dart';
import 'screens/auth/set_new_password_screen.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabaseAnonKey,
  );

  await NotificationService.init();

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  final _appLinks = AppLinks();

  @override
  void initState() {
    super.initState();
    _listenForDeepLinks();
    NotificationService.requestPermissions();
  }

  void _listenForDeepLinks() {
    _appLinks.uriLinkStream.listen(
      (uri) {
        if (uri.host == 'reset-callback') {
          _navigatorKey.currentState?.push(
            MaterialPageRoute(builder: (_) => const SetNewPasswordScreen()),
          );
        }
      },
      onError: (error) {
        debugPrint('Deep link error: $error');
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'Library Management App',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: Supabase.instance.client.auth.onAuthStateChange,
      builder: (context, snapshot) {
        final session = Supabase.instance.client.auth.currentSession;
        if (session != null) {
          return const MainNavScreen();
        }
        return const LoginScreen();
      },
    );
  }
}
