import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geolocator/geolocator.dart';
import 'package:local_auth/local_auth.dart';

class DeviceSettings {
  static final _notes = FlutterLocalNotificationsPlugin();

  static Future<bool> biometric() async {
    try {
      final auth = LocalAuthentication();
      if (!await auth.isDeviceSupported()) return false;
      return await auth.authenticate(localizedReason: 'Unlock SecureU');
    } catch (_) {
      return false;
    }
  }

  /// [always] also needs "Allow all the time" (background location).
  static Future<bool> location({bool always = false}) async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      await Geolocator.openLocationSettings();
      return false;
    }
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) {
      p = await Geolocator.requestPermission();
    }
    final ok = always
        ? p == LocationPermission.always
        : p == LocationPermission.always || p == LocationPermission.whileInUse;
    if (!ok) await Geolocator.openAppSettings();
    return ok;
  }

  static Future<void> _init() => _notes.initialize(
    const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    ),
  );

  static Future<bool> askNotifications() async {
    await _init();
    final android = _notes
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      await android.requestNotificationsPermission();
      return await android.areNotificationsEnabled() ?? false;
    }
    final ios = _notes
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    return await ios?.requestPermissions(alert: true, sound: true) ?? false;
  }

  /// Call this wherever the app needs a pop-up (check the toggle first).
  static Future<void> notify(String title, String body) async {
    await _init();
    await _notes.show(
      0,
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'general',
          'General',
          importance: Importance.max,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
    );
  }
}
