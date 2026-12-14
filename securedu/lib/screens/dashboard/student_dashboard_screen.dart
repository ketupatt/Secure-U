import 'package:flutter/material.dart';
import '../../services/auth_service.dart';
import '../profile/profile_settings_screen.dart';

class StudentDashboardScreen extends StatelessWidget {
  const StudentDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.currentUser;
    final name = user?.userMetadata?['full_name'] ?? user?.email ?? 'Student';

    return Scaffold(
      appBar: AppBar(
        title: const Text('SecureU'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_outline),
            tooltip: 'Profile & Settings',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ProfileSettingsScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Log out',
            onPressed: () => AuthService.instance.signOut(),
          ),
        ],
      ),
      body: Center(
        child: Text('Welcome, $name', style: const TextStyle(fontSize: 20)),
      ),
    );
  }
}
