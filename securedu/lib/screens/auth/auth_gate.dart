import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/auth_service.dart';
import '../dashboard/student_dashboard_screen.dart';
import 'login_screen.dart';
import 'reset_password_screen.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    // The "reset password" state lives in AuthService so it survives the app
    // being opened cold by the email link.
    return ValueListenableBuilder<bool>(
      valueListenable: AuthService.recovering,
      builder: (context, recovering, _) {
        if (recovering) return const ResetPasswordScreen();

        return StreamBuilder<AuthState>(
          stream: AuthService.instance.authChanges,
          builder: (context, snapshot) {
            final session =
                snapshot.data?.session ?? AuthService.instance.currentSession;
            final user = session?.user;

            // Real, VERIFIED accounts go to the dashboard.
            if (user != null &&
                !user.isAnonymous &&
                user.emailConfirmedAt != null) {
              return const StudentDashboardScreen();
            }

            // Logged out, unverified, or a guest: stay on Login.
            return const LoginScreen();
          },
        );
      },
    );
  }
}
