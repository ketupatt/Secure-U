import 'dart:math';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

void main() {
  runApp(const OsemSafetyApp());
}

class OsemSafetyApp extends StatelessWidget {
  const OsemSafetyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'OSEM Safety App',
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Roboto',
        scaffoldBackgroundColor: Colors.white,
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int selectedIndex = 0;
  int totalCases = 4;

  final Color teal = const Color(0xFF159B99);
  final Color gold = const Color(0xFFDCA322);
  final Color darkGreen = const Color(0xFF004D49);

  void showSubmitReport() {
    final titleController = TextEditingController();
    final descriptionController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text(
            'Submit Safety Report',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(
                    labelText: 'Report Title',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 15),
                TextField(
                  controller: descriptionController,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    hintText: 'Describe the incident...',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: teal,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                if (titleController.text.trim().isEmpty) {
                  return;
                }

                setState(() {
                  totalCases++;
                });

                Navigator.pop(context);

                ScaffoldMessenger.of(this.context).showSnackBar(
                  const SnackBar(
                    content: Text('Report submitted successfully!'),
                  ),
                );
              },
              child: const Text('Submit'),
            ),
          ],
        );
      },
    );
  }

  void showCallOsem() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Contact OSEM'),
        content: const Text(
          'Would you like to contact the Office of Security Management?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Connect your official OSEM phone number.'),
                ),
              );
            },
            child: const Text('Continue'),
          ),
        ],
      ),
    );
  }

Future<Position?> getCurrentLocation() async {
  bool serviceEnabled =
      await Geolocator.isLocationServiceEnabled();

  if (!serviceEnabled) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enable your GPS location.'),
        ),
      );
    }
    return null;
  }

  LocationPermission permission =
      await Geolocator.checkPermission();

  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }

  if (permission == LocationPermission.denied ||
      permission == LocationPermission.deniedForever) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Location permission is required for SOS.'),
        ),
      );
    }
    return null;
  }

  try {
    return await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
      ),
    );
  } catch (e) {
    debugPrint('Location error: $e');
    return null;
  }
}

Future<void> showSOS() async {
  final confirmed = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(
          horizontal: 40,
        ),
        child: Container(
          padding: const EdgeInsets.all(25),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                Color(0xFFB00000),
                Color(0xFF650000),
              ],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            borderRadius: BorderRadius.circular(10),
            boxShadow: const [
              BoxShadow(
                color: Colors.black45,
                blurRadius: 10,
                offset: Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'SOS Confirmation',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 12),

              const Text(
                'Do you want to activate SOS and share '
                'your location with OSEM?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                ),
              ),

              const SizedBox(height: 20),

              SOSMapPreview(),

              const SizedBox(height: 25),

              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      onPressed: () {
                        Navigator.pop(dialogContext, true);
                      },
                      child: const Text(
                        'Confirm',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(width: 10),

                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF285D5B),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      onPressed: () {
                        Navigator.pop(dialogContext, false);
                      },
                      child: const Text(
                        'Cancel SOS',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );

  if (confirmed != true || !mounted) return;

  // Capture the student's actual GPS location.
  final position = await getCurrentLocation();

  if (!mounted) return;

  if (position == null) return;

  // Send the emergency alert to the OSEM backend here.
  await sendEmergencyAlert(position);

  if (!mounted) return;

  // Display the activated screen.
  showSOSActivated(position);
}

Future<void> sendEmergencyAlert(Position position) async {
  debugPrint('========== SOS ACTIVATED ==========');
  debugPrint('Latitude: ${position.latitude}');
  debugPrint('Longitude: ${position.longitude}');
  debugPrint('Emergency alert prepared for OSEM');
  debugPrint('===================================');

  // TODO:
  // Connect Firebase or your OSEM backend.
  // Save the student's ID, GPS coordinates,
  // emergency status and activation timestamp.
  // Notify OSEM security personnel.
}

void showSOSActivated(Position position) {
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(
          horizontal: 40,
        ),
        child: Container(
          padding: const EdgeInsets.all(25),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                Color(0xFFB00000),
                Color(0xFF650000),
              ],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            borderRadius: BorderRadius.circular(10),
            boxShadow: const [
              BoxShadow(
                color: Colors.black45,
                blurRadius: 10,
                offset: Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'SOS Activated',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 12),

              const Text(
                'Your location is being shared with OSEM.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                ),
              ),

              const SizedBox(height: 20),

              SOSMapPreview(),

              const SizedBox(height: 15),

              Text(
                'Latitude: ${position.latitude.toStringAsFixed(5)}\n'
                'Longitude: ${position.longitude.toStringAsFixed(5)}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 10,
                ),
              ),

              const SizedBox(height: 15),

              const Text(
                'Tracking... updates continue until OSEM '
                'resolves the case.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                ),
              ),

              const SizedBox(height: 18),

              SizedBox(
                width: 130,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF285D5B),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  onPressed: () async {
                    Navigator.pop(dialogContext);

                    // TODO: Send cancellation request
                    // to the OSEM backend.
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'SOS cancellation requested.',
                        ),
                      ),
                    );
                  },
                  child: const Text('Cancel SOS'),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

  void onNavigationTap(int index) {
    setState(() {
      selectedIndex = index;
    });

    if (index == 1) {
      showSubmitReport();
    } else if (index == 2) {
      showCallOsem();
    } else if (index == 3) {
      showSOS();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    // HEADER
                    buildHeader(),

                    // SAFETY MAP
                    buildSafetyMap(),

                    // OSEM INFORMATION
                    buildOfficeInformation(),
                  ],
                ),
              ),
            ),

            // BOTTOM NAVIGATION
            buildBottomNavigation(),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------
  // HEADER SECTION
  // --------------------------------------------------

  Widget buildHeader() {
    return SizedBox(
      height: 308,
      child: Stack(
        children: [
          // Background illustration
          Positioned.fill(
            child: CustomPaint(
              painter: MosqueBackgroundPainter(),
            ),
          ),

          // Header content
          Padding(
            padding: const EdgeInsets.fromLTRB(25, 22, 25, 15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 34),

                const Text(
                  'Hello,',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.black87,
                  ),
                ),

                const Text(
                  'Lyna Aznin',
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF202B2A),
                  ),
                ),

                const SizedBox(height: 20),

                // TOTAL CASES CARD
                Container(
                  height: 76,
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFF19A6A1),
                        Color(0xFF004C48),
                      ],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.25),
                        blurRadius: 7,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text(
                            'Total Cases Submitted',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$totalCases',
                            style: const TextStyle(
                              fontSize: 25,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),

                      const Padding(
                        padding: EdgeInsets.only(right: 7),
                        child: Icon(
                          Icons.verified_user_outlined,
                          color: Colors.white,
                          size: 60,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // ACTION BUTTONS
                Row(
                  children: [
                    Expanded(
                      child: buildActionButton(
                        title: 'Submit\nReport',
                        icon: Icons.description_outlined,
                        color: const Color(0xFFDCA322),
                        onTap: showSubmitReport,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: buildActionButton(
                        title: 'Call\nOSEM',
                        icon: Icons.phone_in_talk,
                        color: const Color(0xFF303030),
                        onTap: showCallOsem,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget buildActionButton({
    required String title,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      height: 68,
      child: Material(
        color: color,
        borderRadius: BorderRadius.circular(12),
        elevation: 4,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
                Icon(
                  icon,
                  color: Colors.white,
                  size: 37,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // SAFETY MAP SECTION
  // --------------------------------------------------

  Widget buildSafetyMap() {
    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        children: [
          Text(
            'Safety Map',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: teal,
            ),
          ),

          const SizedBox(height: 13),

          Container(
            height: 130,
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.circular(9),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.25),
                  blurRadius: 5,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: HeatMapPainter(),
                  ),
                ),

                const Positioned(
                  top: 5,
                  left: 0,
                  right: 0,
                  child: Text(
                    'SecureU HeatMap',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // OFFICE INFORMATION SECTION
  // --------------------------------------------------

  Widget buildOfficeInformation() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 15,
        vertical: 20,
      ),
      color: const Color(0xFFFFE9BB),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // SECURITY LOGO PLACEHOLDER
          Container(
            width: 80,
            height: 90,
            decoration: BoxDecoration(
              color: const Color(0xFF007D72),
              shape: BoxShape.circle,
              border: Border.all(
                color: const Color(0xFFDCA322),
                width: 3,
              ),
            ),
            child: const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.shield,
                  color: Color(0xFFFFD45E),
                  size: 35,
                ),
                Text(
                  'SECURITY',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 15),

          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'OFFICE OF SECURITY MANAGEMENT',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  '(OSeM)',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'IIUM AUXILIARY POLICE\n'
                  'International Islamic University\n'
                  'Malaysia\n'
                  'P.O. Box 10, 50728\n'
                  'Kuala Lumpur, Malaysia.',
                  style: TextStyle(
                    fontSize: 10,
                    height: 1.4,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // BOTTOM NAVIGATION BAR
  // --------------------------------------------------

  Widget buildBottomNavigation() {
    final icons = [
      Icons.home_filled,
      Icons.edit_document,
      Icons.person,
      Icons.notifications,
    ];

    return SizedBox(
      height: 91,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Positioned(
            left: 8,
            right: 8,
            top: 15,
            child: Container(
              height: 34,
              decoration: BoxDecoration(
                color: gold,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: List.generate(
                  icons.length,
                  (index) {
                    return GestureDetector(
                      onTap: () => onNavigationTap(index),
                      child: SizedBox(
                        width: 48,
                        height: 40,
                        child: Icon(
                          icons[index],
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),

          // FLOATING SOS BUTTON
          Positioned(
            top: -12,
            child: GestureDetector(
              onTap: showSOS,
              child: Container(
                height: 53,
                width: 53,
                decoration: BoxDecoration(
                  color: const Color(0xFFA60000),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white,
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.3),
                      blurRadius: 5,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.notifications_active,
                      color: Colors.white,
                      size: 23,
                    ),
                    Text(
                      'SOS',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ==================================================
// CUSTOM MOSQUE BACKGROUND
// ==================================================

class MosqueBackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final skyPaint = Paint()
      ..shader = const LinearGradient(
        colors: [
          Color(0xFFD7F0EE),
          Color(0xFFFFEACD),
          Color(0xFF9CCDC8),
        ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(
        Rect.fromLTWH(0, 0, size.width, size.height),
      );

    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      skyPaint,
    );

    final buildingPaint = Paint()
      ..color = const Color(0xFFB5D6D1).withOpacity(0.7);

    final darkBuildingPaint = Paint()
      ..color = const Color(0xFF85B8B4).withOpacity(0.7);

    // Distant mosque buildings
    canvas.drawRect(
      Rect.fromLTWH(0, 85, size.width, 130),
      buildingPaint,
    );

    // Left dome
    canvas.drawCircle(
      Offset(size.width * 0.19, 49),
      20,
      buildingPaint,
    );

    canvas.drawRect(
      Rect.fromLTWH(
        size.width * 0.13,
        48,
        40,
        70,
      ),
      buildingPaint,
    );

    // Center dome
    canvas.drawCircle(
      Offset(size.width * 0.31, 80),
      16,
      darkBuildingPaint,
    );

    canvas.drawRect(
      Rect.fromLTWH(
        size.width * 0.26,
        80,
        32,
        40,
      ),
      darkBuildingPaint,
    );

    // Right large dome
    canvas.drawCircle(
      Offset(size.width * 0.76, 92),
      24,
      buildingPaint,
    );

    canvas.drawRect(
      Rect.fromLTWH(
        size.width * 0.69,
        92,
        50,
        45,
      ),
      buildingPaint,
    );

    // Minaret
    canvas.drawRect(
      Rect.fromLTWH(
        size.width * 0.87,
        48,
        12,
        92,
      ),
      darkBuildingPaint,
    );

    final minaretTop = Path()
      ..moveTo(size.width * 0.87, 48)
      ..lineTo(size.width * 0.876, 29)
      ..lineTo(size.width * 0.895, 22)
      ..lineTo(size.width * 0.915, 29)
      ..lineTo(size.width * 0.92, 48)
      ..close();

    canvas.drawPath(minaretTop, darkBuildingPaint);

    // Green landscape
    final landscape = Path()
      ..moveTo(0, 175)
      ..quadraticBezierTo(50, 135, 100, 165)
      ..quadraticBezierTo(180, 120, 235, 165)
      ..quadraticBezierTo(290, 135, size.width, 170)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(
      landscape,
      Paint()..color = const Color(0xFF9FCFC3).withOpacity(0.65),
    );

    final foreground = Path()
      ..moveTo(0, 210)
      ..quadraticBezierTo(100, 170, 160, 215)
      ..quadraticBezierTo(240, 175, size.width, 210)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(
      foreground,
      Paint()..color = const Color(0xFF80BDB1).withOpacity(0.5),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ==================================================
// CUSTOM SAFETY HEATMAP
// ==================================================

class HeatMapPainter extends CustomPainter {

  @override
  void paint(Canvas canvas, Size size) {
    final background = Paint()
      ..color = const Color(0xFF080A0B);

    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      background,
    );

    final random = Random(12);

    // Draw map roads
    final roadPaint = Paint()
      ..color = const Color(0xFF454545).withOpacity(0.6)
      ..strokeWidth = 0.8
      ..style = PaintingStyle.stroke;

    for (int i = 0; i < 24; i++) {
      final path = Path();

      double x = random.nextDouble() * size.width;
      double y = random.nextDouble() * size.height;

      path.moveTo(x, y);

      for (int j = 0; j < 3; j++) {
        x += random.nextDouble() * 40 - 20;
        y += random.nextDouble() * 25 - 12;

        path.lineTo(x, y);
      }

      canvas.drawPath(path, roadPaint);
    }

    // Draw heatmap markers
    final markerColors = [
      const Color(0xFFE7E7E7),
      const Color(0xFFCE3B35),
      const Color(0xFF4F9E9E),
      const Color(0xFFE2B747),
      const Color(0xFFB4D3D0),
    ];

    final markerPaint = Paint();

    final positions = [
      Offset(0.40, 0.23),
      Offset(0.46, 0.32),
      Offset(0.50, 0.19),
      Offset(0.56, 0.25),
      Offset(0.62, 0.18),
      Offset(0.38, 0.40),
      Offset(0.45, 0.45),
      Offset(0.53, 0.50),
      Offset(0.62, 0.40),
      Offset(0.70, 0.48),
      Offset(0.75, 0.32),
      Offset(0.33, 0.55),
      Offset(0.43, 0.65),
      Offset(0.52, 0.70),
      Offset(0.65, 0.65),
      Offset(0.74, 0.72),
      Offset(0.58, 0.83),
      Offset(0.40, 0.80),
      Offset(0.29, 0.35),
    ];

    for (int i = 0; i < positions.length; i++) {
      final position = Offset(
        positions[i].dx * size.width,
        positions[i].dy * size.height,
      );

      markerPaint.color = markerColors[i % markerColors.length];

      // Glow
      canvas.drawCircle(
        position,
        7,
        Paint()
          ..color = markerPaint.color.withOpacity(0.15)
          ..maskFilter = const MaskFilter.blur(
            BlurStyle.normal,
            5,
          ),
      );

      // Marker
      canvas.drawCircle(
        position,
        4.5,
        markerPaint,
      );

      // White outline
      canvas.drawCircle(
        position,
        4.5,
        Paint()
          ..color = Colors.white.withOpacity(0.8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.7,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class SOSMapPreview extends StatelessWidget {
  const SOSMapPreview({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 235,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: Colors.white70,
          width: 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        'assets/images/iium_map.png',
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            color: const Color(0xFFE6E5D9),
            child: const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.location_on,
                    color: Colors.red,
                    size: 45,
                  ),
                  Text(
                    'IIUM Campus Map',
                    style: TextStyle(
                      color: Colors.black87,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    'Map image not available',
                    style: TextStyle(
                      color: Colors.black54,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}