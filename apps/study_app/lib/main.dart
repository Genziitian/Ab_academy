import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'data/api.dart';
import 'data/billing.dart';
import 'screens/courses_screen.dart';
import 'screens/sign_in_screen.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Config.hasBackend) {
    await Supabase.initialize(url: Config.supabaseUrl, publishableKey: Config.supabaseAnonKey);
    // Purchases must be listened for from launch, so one that finished while
    // the app was closed is confirmed and unlocked.
    await Billing.instance.start();
  }
  runApp(const StudyApp());
}

class StudyApp extends StatelessWidget {
  const StudyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: Config.appName,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: Config.hasBackend ? const _Gate() : const _NotConfigured(),
    );
  }
}

/// Sign-in or the courses, following the Supabase session.
class _Gate extends StatelessWidget {
  const _Gate();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: db.auth.onAuthStateChange,
      builder: (context, _) {
        if (db.auth.currentSession == null) return const SignInScreen();
        return const _SignedIn();
      },
    );
  }
}

class _SignedIn extends StatefulWidget {
  const _SignedIn();

  @override
  State<_SignedIn> createState() => _SignedInState();
}

class _SignedInState extends State<_SignedIn> {
  @override
  void initState() {
    super.initState();
    // Re-checks purchases Play holds but the server has not recorded (app
    // closed before confirmation). Already-recorded ones are a no-op.
    Billing.instance.restore().catchError((_) {});
  }

  @override
  Widget build(BuildContext context) => CoursesScreen(key: ValueKey(Api.userId));
}

class _NotConfigured extends StatelessWidget {
  const _NotConfigured();

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Text(
          'Build with --dart-define-from-file=app_config.json (see app_config.example.json).',
          textAlign: TextAlign.center,
        ),
      ),
    ),
  );
}
