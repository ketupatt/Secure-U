import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../modules/sos/sos_screen.dart';
import '../../core/app_colors.dart';
import '../../core/app_routes.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _studentName = 'Student';
  int _totalCases = 0;
  bool _isLoadingDashboard = true;
  String? _dashboardError;

  // IIUM Gombak campus approximate centre.
  static const LatLng campusLocation = LatLng(3.25307, 101.73636);

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  /// Loads the signed-in student's profile and their own incident count.
  /// RLS on both tables should also restrict access to the current user.
  Future<void> _loadDashboardData() async {
    setState(() {
      _isLoadingDashboard = true;
      _dashboardError = null;
    });

    try {
      final supabase = Supabase.instance.client;
      final user = supabase.auth.currentUser;

      if (user == null) {
        throw Exception('No signed-in user was found. Please log in again.');
      }

      final profile = await supabase
          .from('profiles')
          .select('full_name')
          .eq('id', user.id)
          .maybeSingle();

      // Select only IDs and page through the results so the count remains
      // accurate even if the student has more than the API's row limit.
      // The user_id filter and RLS protect this query.
      var reportCount = 0;
      var start = 0;
      const pageSize = 1000;

      while (true) {
        final page = await supabase
            .from('incident_reports')
            .select('id')
            .eq('user_id', user.id)
            .range(start, start + pageSize - 1);

        reportCount += page.length;
        if (page.length < pageSize) break;
        start += page.length;
      }

      final profileName = profile?['full_name']?.toString().trim();
      final metadataName = user.userMetadata?['full_name']?.toString().trim();

      final resolvedName = (profileName != null && profileName.isNotEmpty)
          ? profileName
          : (metadataName != null && metadataName.isNotEmpty)
          ? metadataName
          : 'Student';

      if (!mounted) return;

      setState(() {
        _studentName = resolvedName;
        _totalCases = reportCount;
        _isLoadingDashboard = false;
        _dashboardError = null;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isLoadingDashboard = false;
        _dashboardError = error.toString();
      });
    }
  }

  void _showSosDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const SosScreen(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F8),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadDashboardData,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(child: _buildHeader(context)),
                    SliverToBoxAdapter(child: _buildDashboardContent(context)),
                  ],
                ),
              ),
            ),
            _buildBottomNavigation(context),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------
  // HEADER
  // --------------------------------------------------

  Widget _buildHeader(BuildContext context) {
    return SizedBox(
      height: 335,
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/images/Dashboard_background1.png',
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              errorBuilder: (context, error, stackTrace) {
                return Container(color: AppColors.lightTeal);
              },
            ),
          ),

          // Soft overlay to improve text readability.
          Positioned.fill(
            child: Container(color: Colors.white.withValues(alpha: 0.23)),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Welcome back 👋',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.darkGreen,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _studentName,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: AppColors.navy,
                          ),
                        ),
                        const Text(
                          'Your campus safety companion',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.darkGreen,
                          ),
                        ),
                      ],
                    ),

                    Container(
                      width: 49,
                      height: 49,
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.gold, width: 2),
                      ),
                      child: ClipOval(
                        child: Image.asset(
                          'assets/images/SecureU_logo.jpg',
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) {
                            return const Icon(
                              Icons.shield_outlined,
                              color: AppColors.teal,
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 23),

                _buildTotalCasesCard(),

                const SizedBox(height: 13),

                Row(
                  children: [
                    Expanded(
                      child: _buildActionButton(
                        title: 'Submit Report',
                        subtitle: 'Report an incident',
                        icon: Icons.edit_document,
                        color: AppColors.gold,
                        onTap: () async {
                          await Navigator.pushNamed(
                            context,
                            AppRoutes.incidentReporting,
                          );
                          if (mounted) {
                            await _loadDashboardData();
                          }
                        },
                      ),
                    ),

                    const SizedBox(width: 12),

                    Expanded(
                      child: _buildActionButton(
                        title: 'Call OSEM',
                        subtitle: 'Contact campus security',
                        icon: Icons.phone_in_talk,
                        color: AppColors.darkGreen,
                        onTap: () {
                          _callOsem(context);
                        },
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

  // --------------------------------------------------
  // TOTAL CASES CARD
  // --------------------------------------------------

  Widget _buildTotalCasesCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.teal.withValues(alpha: 0.15)),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkGreen.withValues(alpha: 0.07),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            height: 45,
            width: 45,
            decoration: BoxDecoration(
              color: AppColors.lightTeal,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.shield_outlined,
              color: AppColors.teal,
              size: 27,
            ),
          ),

          const SizedBox(width: 13),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'TOTAL CASES SUBMITTED',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: Colors.black54,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _isLoadingDashboard
                      ? '...'
                      : _dashboardError != null
                      ? '—'
                      : '$_totalCases',
                  style: const TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.bold,
                    color: AppColors.darkGreen,
                  ),
                ),
                Text(
                  _dashboardError != null
                      ? 'Unable to load reports. Pull down to retry.'
                      : 'Your submitted incident reports',
                  style: const TextStyle(fontSize: 10, color: Colors.black54),
                ),
              ],
            ),
          ),

          const Icon(Icons.trending_up, color: AppColors.teal, size: 23),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // ACTION BUTTONS
  // --------------------------------------------------

  Widget _buildActionButton({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: 75,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 9,
                      ),
                    ),
                  ],
                ),
              ),

              Icon(icon, color: Colors.white, size: 25),
            ],
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // DASHBOARD CONTENT
  // --------------------------------------------------

  Widget _buildDashboardContent(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 21, 18, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeading(
            'Campus Safety Map',
            'Explore the IIUM Gombak campus',
          ),

          const SizedBox(height: 12),

          _buildRealCampusMap(),

          const SizedBox(height: 23),

          _buildSectionHeading(
            'Campus Announcements',
            'Important updates from OSEM.',
          ),

          const SizedBox(height: 12),

          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
            child: InkWell(
              onTap: () =>
                  Navigator.pushNamed(context, AppRoutes.announcements),
              borderRadius: BorderRadius.circular(15),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: AppColors.teal.withValues(alpha: 0.18),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 45,
                      height: 45,
                      decoration: BoxDecoration(
                        color: AppColors.lightGold,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.campaign_rounded,
                        color: AppColors.darkGreen,
                        size: 25,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Campus Safety Updates',
                            style: TextStyle(
                              color: AppColors.darkGreen,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'View the latest announcements and alerts.',
                            style: TextStyle(
                              color: Colors.black54,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      color: AppColors.teal,
                      size: 16,
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 23),

          _buildSectionHeading(
            'Campus Security',
            'Need assistance? Contact OSEM.',
          ),

          const SizedBox(height: 12),

          _buildOsemCard(),

          const SizedBox(height: 15),
        ],
      ),
    );
  }

  Widget _buildSectionHeading(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppColors.darkGreen,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          style: const TextStyle(fontSize: 11, color: Colors.black54),
        ),
      ],
    );
  }

  Future<void> _callOsem(BuildContext context) async {
    final Uri phoneUri = Uri(scheme: 'tel', path: '+60364215555');

    try {
      final bool launched = await launchUrl(phoneUri);

      if (!launched && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to open the phone dialler.')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to open the phone dialler.')),
        );
      }
    }
  }

  // --------------------------------------------------
  // REAL IIUM CAMPUS MAP
  // --------------------------------------------------

  Widget _buildRealCampusMap() {
    return Container(
      height: 225,
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.lightTeal,
        borderRadius: BorderRadius.circular(17),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.07),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          FlutterMap(
            options: const MapOptions(
              initialCenter: campusLocation,
              initialZoom: 15,
              minZoom: 12,
              maxZoom: 19,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.secure_u',
              ),

              MarkerLayer(
                markers: [
                  Marker(
                    point: campusLocation,
                    width: 115,
                    height: 65,
                    child: Column(
                      children: [
                        const Icon(
                          Icons.location_on,
                          color: AppColors.sosRed,
                          size: 35,
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'IIUM Gombak',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              color: AppColors.darkGreen,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),

          // Map title
          Positioned(
            top: 10,
            left: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                children: [
                  Icon(Icons.map_outlined, color: AppColors.teal, size: 16),
                  SizedBox(width: 5),
                  Text(
                    'IIUM Campus',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: AppColors.darkGreen,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Map attribution
          Positioned(
            bottom: 5,
            right: 7,
            child: Container(
              color: Colors.white.withValues(alpha: 0.85),
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              child: const Text(
                '© OpenStreetMap contributors',
                style: TextStyle(fontSize: 8, color: Colors.black87),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // OSEM INFORMATION
  // --------------------------------------------------

  Widget _buildOsemCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.lightGold,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Container(
            height: 67,
            width: 67,
            padding: const EdgeInsets.all(4),
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: ClipOval(
              child: Image.asset(
                'assets/images/Osem_Logo.jpg',
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) {
                  return const Icon(
                    Icons.shield,
                    color: AppColors.teal,
                    size: 35,
                  );
                },
              ),
            ),
          ),

          const SizedBox(width: 13),

          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Office of Security Management',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.darkGreen,
                  ),
                ),

                SizedBox(height: 4),

                Text(
                  'IIUM Auxiliary Police\n'
                  'International Islamic University Malaysia\n'
                  'Jalan Gombak, 53100 Kuala Lumpur',
                  style: TextStyle(
                    fontSize: 10,
                    height: 1.5,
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
  // BOTTOM NAVIGATION
  // --------------------------------------------------

  Widget _buildBottomNavigation(BuildContext context) {
    return Container(
      height: 73,
      padding: const EdgeInsets.fromLTRB(9, 7, 9, 9),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Container(
            height: 55,
            decoration: BoxDecoration(
              color: AppColors.gold,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _navItem(
                  icon: Icons.home_rounded,
                  label: 'Home',
                  active: true,
                  onTap: () {},
                ),

                _navItem(
                  icon: Icons.description_outlined,
                  label: 'Reports',
                  onTap: () =>
                      Navigator.pushNamed(context, AppRoutes.myReports),
                ),

                const SizedBox(width: 55),

                _navItem(
                  icon: Icons.person_outline,
                  label: 'Profile',
                  onTap: () => Navigator.pushNamed(context, AppRoutes.profile),
                ),

                _navItem(
                  icon: Icons.notifications_none,
                  label: 'Alerts',
                  onTap: () =>
                      Navigator.pushNamed(context, AppRoutes.notifications),
                ),
              ],
            ),
          ),

          Positioned(
            top: -12,
            child: HoldToSosButton(
              onActivated: () {
                _showSosDialog(context);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _navItem({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool active = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 55,
        height: 55,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 21,
              color: active ? AppColors.darkGreen : Colors.white,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 9,
                fontWeight: active ? FontWeight.bold : FontWeight.normal,
                color: active ? AppColors.darkGreen : Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class HoldToSosButton extends StatefulWidget {
  const HoldToSosButton({super.key, required this.onActivated});

  final VoidCallback onActivated;

  @override
  State<HoldToSosButton> createState() => _HoldToSosButtonState();
}

class _HoldToSosButtonState extends State<HoldToSosButton> {
  Timer? _timer;

  double progress = 0;
  bool isHolding = false;

  static const int holdDuration = 4;

  void _startHolding() {
    if (isHolding) return;

    setState(() {
      isHolding = true;
      progress = 0;
    });

    int elapsedMilliseconds = 0;

    _timer = Timer.periodic(const Duration(milliseconds: 50), (timer) {
      elapsedMilliseconds += 50;

      if (!mounted) {
        timer.cancel();
        return;
      }

      setState(() {
        progress = elapsedMilliseconds / (holdDuration * 1000);
      });

      if (elapsedMilliseconds >= holdDuration * 1000) {
        timer.cancel();

        setState(() {
          progress = 1;
          isHolding = false;
        });

        widget.onActivated();
      }
    });
  }

  void _stopHolding() {
    if (!isHolding) return;

    _timer?.cancel();

    setState(() {
      isHolding = false;
      progress = 0;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _startHolding(),
      onPointerUp: (_) => _stopHolding(),
      onPointerCancel: (_) => _stopHolding(),
      child: Container(
        height: 65,
        width: 65,
        decoration: BoxDecoration(
          color: const Color(0xFFB00020),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              height: 57,
              width: 57,
              child: CircularProgressIndicator(
                value: progress,
                strokeWidth: 3,
                backgroundColor: Colors.white24,
                valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            ),

            const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.sos, color: Colors.white, size: 27),
                Text(
                  'SOS',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 9,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
