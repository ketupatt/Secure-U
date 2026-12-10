
import 'package:flutter/material.dart';

import 'core/app_colors.dart';
import 'core/app_routes.dart';
import 'modules/dashboard/home_screen.dart';

void main() {
  runApp(const SecureUApp());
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

      home: const HomeScreen(),

      routes: {
        AppRoutes.dashboard: (context) => const HomeScreen(),

        AppRoutes.myReports: (context) =>
            const PlaceholderScreen(
              title: 'My Reports',
              description: 'View and track your submitted reports.',
              icon: Icons.description_outlined,
            ),

        AppRoutes.reportDetails: (context) =>
            const PlaceholderScreen(
              title: 'Report Details',
              description: 'View your incident report information.',
              icon: Icons.article_outlined,
            ),

        AppRoutes.sos: (context) =>
            const PlaceholderScreen(
              title: 'Emergency SOS',
              description: 'Your emergency module will be implemented here.',
              icon: Icons.sos,
            ),

        AppRoutes.notifications: (context) =>
            const PlaceholderScreen(
              title: 'Notifications',
              description: 'View your latest notifications and updates.',
              icon: Icons.notifications_outlined,
            ),

        AppRoutes.profile: (context) =>
            const PlaceholderScreen(
              title: 'Profile',
              description: 'Student profile will be connected with Person 1.',
              icon: Icons.person_outline,
            ),

        AppRoutes.incidentReporting: (context) =>
            const PlaceholderScreen(
              title: 'Submit Incident Report',
              description: 'This screen will be provided by Person 1.',
              icon: Icons.edit_document,
            ),

        AppRoutes.login: (context) =>
            const PlaceholderScreen(
              title: 'Login',
              description: 'Authentication will be provided by Person 1.',
              icon: Icons.lock_outline,
            ),
      },
    );
  }
}

// Temporary screen for navigation testing.
// We will replace these screens with the actual modules later.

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
                child: const Text('Back to Dashboard'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
