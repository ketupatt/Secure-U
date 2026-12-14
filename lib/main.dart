
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Core
import 'core/app_colors.dart';
import 'core/app_routes.dart';

// Your existing modules
import 'modules/dashboard/home_screen.dart';
import 'modules/sos/sos_screen.dart';
import 'modules/reports/my_reports.dart';
import 'modules/notifications/notifications_screen.dart';

// Person 1's authentication
import 'screens/auth/welcome.dart';
import 'screens/auth/login_screen.dart';

// Person 1's modules
import 'screens/incident/incident_form_screen.dart';
import 'screens/profile/profile_settings_screen.dart';

// Services and widgets
import 'services/auth_service.dart';
import 'widgets/app_lock.dart';

// Supabase configuration
const String _supabaseUrl =
    String.fromEnvironment('SUPABASE_URL');

const String _supabasePublishableKey =
    String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);

  // Check Supabase configuration
  if (_supabaseUrl.isEmpty ||
      _supabasePublishableKey.isEmpty) {
    runApp(const MissingConfigApp());
    return;
  }

  // Initialize Supabase
  await Supabase.initialize(
    url: _supabaseUrl,
    publishableKey: _supabasePublishableKey,
    authOptions: const FlutterAuthClientOptions(
      authFlowType: AuthFlowType.pkce,
    ),
  );

  // Listen for authentication and password recovery events
  AuthService.instance.startListening();

  runApp(const SecureUApp());
}

class MissingConfigApp extends StatelessWidget {
  const MissingConfigApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'SecureU is not configured.\n'
              'Please run with --dart-define-from-file=env.json',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}

class SecureUApp extends StatelessWidget {
  const SecureUApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SecureU',
      debugShowCheckedModeBanner: false,

      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Roboto',
        scaffoldBackgroundColor: AppColors.background,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.teal,
        ),
      ),

      // Start with Person 1's welcome and onboarding.
      home: const WelcomeScreen(),

      // Protect the app and close the keyboard when tapping outside fields.
      builder: (context, child) {
        final media = MediaQuery.of(context);

        return MediaQuery(
          data: media.copyWith(
            textScaler: media.textScaler.clamp(
              minScaleFactor: 0.9,
              maxScaleFactor: 1.3,
            ),
          ),
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () {
              FocusManager.instance.primaryFocus?.unfocus();
            },
            child: AppLock(child: child!),
          ),
        );
      },

      // Combined application navigation
      routes: {
        // Dashboard
        AppRoutes.dashboard: (context) =>
            const HomeScreen(),

        // Reports
        AppRoutes.myReports: (context) =>
            const MyReportsScreen(),

        AppRoutes.reportDetails: (context) =>
            const PlaceholderScreen(
              title: 'Report Details',
              description: 'View your incident report information.',
              icon: Icons.article_outlined,
            ),

        // Emergency SOS
        AppRoutes.sos: (context) =>
            const SosScreen(),

        // Notifications
        AppRoutes.notifications: (context) =>
            const NotificationsScreen(),

        // Authentication
        AppRoutes.login: (context) =>
            const LoginScreen(),

        // Incident reporting
        AppRoutes.incidentReporting: (context) =>
            const IncidentFormScreen(),

        // Profile and settings
        AppRoutes.profile: (context) =>
            const ProfileSettingsScreen(),
      },
    );
  }
}

// Temporary screen for modules not yet fully connected.
class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
  });

  final String title;
  final String description;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        backgroundColor: AppColors.teal,
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 75,
                color: AppColors.teal,
              ),
              const SizedBox(height: 20),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                  color: AppColors.darkGreen,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                description,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.black54,
                ),
              ),
              const SizedBox(height: 25),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.teal,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(context),
                child: const Text('Back'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
