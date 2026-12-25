import 'package:flutter/widgets.dart';

class AppRoutes {
  /// Lets the password reset screen open a page after it closes.
  static final navigatorKey = GlobalKey<NavigatorState>();

  // Main navigation
  static const String dashboard = '/dashboard';

  // Report Management
  static const String myReports = '/my-reports';
  static const String reportDetails = '/report-details';

  // Emergency SOS
  static const String sos = '/sos';

  // Notifications
  static const String notifications = '/notifications';

  // Campus Announcements
  static const String announcements = '/announcements';

  // Person 1's modules
  static const String login = '/login';
  static const String incidentReporting = '/incident-reporting';
  static const String profile = '/profile';
}
