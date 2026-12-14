import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/app_colors.dart';
import 'services/auth_service.dart';
import 'widgets/app_lock.dart';
import 'screens/auth/welcome.dart';
import 'screens/incident/incident_form_screen.dart';
import 'screens/profile/profile_settings_screen.dart';

const String _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const String _supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

enum StartScreen { welcome, incident, profile }

// Developer shortcut: flutter run --dart-define=START_SCREEN=profile
// Ignored in release builds, which always open the Welcome screen.
const String _startName = String.fromEnvironment(
  'START_SCREEN',
  defaultValue: 'welcome',
);
StartScreen get kStartScreen => kReleaseMode
    ? StartScreen.welcome
    : StartScreen.values.firstWhere(
        (e) => e.name == _startName,
        orElse: () => StartScreen.welcome,
      );

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Phone app: portrait only.
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  if (_supabaseUrl.isEmpty || _supabaseAnonKey.isEmpty) {
    runApp(const _MissingConfigApp());
    return;
  }

  await Supabase.initialize(
    url: _supabaseUrl,
    publishableKey: _supabaseAnonKey,
    authOptions: const FlutterAuthClientOptions(
      authFlowType: AuthFlowType.pkce, // no tokens inside deep-link URLs
    ),
  );
  AuthService.instance.startListening(); // catches password-reset links early

  runApp(const SecureUApp());
}

/// Shown instead of a crash when the app was built without --dart-define keys.
class _MissingConfigApp extends StatelessWidget {
  const _MissingConfigApp();
  @override
  Widget build(BuildContext context) => const MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'App is not configured.\nBuild with --dart-define-from-file=.env',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    ),
  );
}

class SecureUApp extends StatelessWidget {
  const SecureUApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SecuredU',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          // Keeps layouts from overflowing when the phone's text size is large.
          data: media.copyWith(
            textScaler: media.textScaler.clamp(
              minScaleFactor: 0.9,
              maxScaleFactor: 1.3,
            ),
          ),
          // Tap outside a field to close the keyboard.
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
            child: AppLock(child: child!),
          ),
        );
      },
      home: switch (kStartScreen) {
        StartScreen.welcome => const WelcomeScreen(),
        StartScreen.incident => const IncidentFormScreen(),
        StartScreen.profile => const ProfileSettingsScreen(),
      },
    );
  }
}
