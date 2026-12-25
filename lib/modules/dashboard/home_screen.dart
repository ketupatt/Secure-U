import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../modules/sos/sos_screen.dart';
import '../../core/app_colors.dart';
import '../../core/app_routes.dart';

/// Aggregated campus-area forecast zones from the existing ARIMA predictions.
/// These are area centroids and relative risk levels, not exact incident
/// coordinates or individual report records.
class CampusIncidentZone {
  final String name;
  final String level;
  final int? change;
  final LatLng point;
  final DateTime? generatedAt;

  const CampusIncidentZone({
    required this.name,
    required this.level,
    required this.change,
    required this.point,
    required this.generatedAt,
  });

  static CampusIncidentZone? tryFromMap(Map<String, dynamic> map) {
    final name = map['name']?.toString().trim() ?? '';
    final levelValue = map['level']?.toString() ?? 'Low';
    final lat = double.tryParse(map['lat']?.toString() ?? '');
    final lng = double.tryParse(map['lng']?.toString() ?? '');

    if (name.isEmpty || lat == null || lng == null) return null;
    if (lat < -90 || lat > 90 || lng < -180 || lng > 180) return null;

    final level = const ['High', 'Medium', 'Low'].contains(levelValue)
        ? levelValue
        : 'Low';
    final change = int.tryParse(map['change']?.toString() ?? '');
    final generatedValue = map['generated_at']?.toString();
    final generatedAt = generatedValue == null
        ? null
        : DateTime.tryParse(generatedValue);

    return CampusIncidentZone(
      name: name,
      level: level,
      change: change,
      point: LatLng(lat, lng),
      generatedAt: generatedAt,
    );
  }

  Color get color {
    switch (level) {
      case 'High':
        return const Color(0xFFD0362C);
      case 'Medium':
        return const Color(0xFFE4A52F);
      default:
        return const Color(0xFF269B72);
    }
  }

  String get riskLabel {
    switch (level) {
      case 'High':
        return 'High predicted risk';
      case 'Medium':
        return 'Moderate predicted risk';
      default:
        return 'Low predicted risk';
    }
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'level': level,
      'change': change,
      'lat': point.latitude,
      'lng': point.longitude,
      'generated_at': generatedAt?.toIso8601String(),
    };
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _studentName = 'Student';
  int _totalCases = 0;
  int _unreadNotificationCount = 0;
  RealtimeChannel? _notificationChannel;
  bool _isLoadingDashboard = true;
  String? _dashboardError;

  List<CampusIncidentZone> _campusZones = [];
  bool _isLoadingCampusZones = true;
  String? _campusMapError;
  DateTime? _campusMapUpdatedAt;

  // IIUM Gombak campus approximate centre.
  static const LatLng campusLocation = LatLng(3.25307, 101.73636);

  // The mobile map checks Supabase at most once every seven days per device/browser.
  static const Duration _campusMapRefreshInterval = Duration(days: 7);
  static const String _campusMapCacheKey = 'secureu_campus_map_zones_v1';
  static const String _campusMapLastFetchKey =
      'secureu_campus_map_last_fetch_v1';

  @override
  void initState() {
    super.initState();
    _refreshDashboard();
    _subscribeToNotificationChanges();
  }

  @override
  void dispose() {
    final channel = _notificationChannel;
    if (channel != null) {
      unawaited(Supabase.instance.client.removeChannel(channel));
    }
    super.dispose();
  }

  Future<void> _refreshDashboard() async {
    await Future.wait([
      _loadDashboardData(),
      _loadCampusIncidentZones(),
      _loadUnreadNotificationCount(),
    ]);
  }

  Future<void> _loadUnreadNotificationCount() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return;

    try {
      final unreadRows = await client
          .from('Notification')
          .select('notificationID')
          .eq('user_id', user.id)
          .eq('is_read', false);

      if (!mounted) return;
      setState(() => _unreadNotificationCount = unreadRows.length);
    } catch (_) {
      // Keep the last known badge count if the network is temporarily unavailable.
    }
  }

  void _subscribeToNotificationChanges() {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return;

    _notificationChannel = client
        .channel('secureu-home-notification-badge-${user.id}')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'Notification',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: user.id,
          ),
          callback: (_) => _loadUnreadNotificationCount(),
        )
        .subscribe();
  }

  /// Loads the latest aggregated ARIMA forecast zones.
  /// A local cache limits Supabase refreshes to once every seven days per device.
  Future<void> _loadCampusIncidentZones({bool forceRefresh = false}) async {
    final prefs = await SharedPreferences.getInstance();
    final cachedZones = _readCachedCampusZones(prefs);
    final lastFetchMillis = prefs.getInt(_campusMapLastFetchKey);
    final lastFetchAt = lastFetchMillis == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(lastFetchMillis);
    final cacheIsFresh =
        cachedZones.isNotEmpty &&
        lastFetchAt != null &&
        DateTime.now().difference(lastFetchAt) < _campusMapRefreshInterval;

    if (!forceRefresh && cacheIsFresh) {
      _applyCampusZones(cachedZones);
      return;
    }

    if (mounted) {
      setState(() {
        _isLoadingCampusZones = true;
        _campusMapError = null;
      });
    }

    try {
      final response = await Supabase.instance.client.rpc(
        'get_mobile_campus_incident_zones',
      );

      if (response is! List) {
        throw Exception('Unexpected campus forecast response.');
      }

      var zones = response
          .whereType<Map>()
          .map(
            (row) =>
                CampusIncidentZone.tryFromMap(Map<String, dynamic>.from(row)),
          )
          .whereType<CampusIncidentZone>()
          .toList();

      // The RPC may return more than one saved forecast generation.
      // Keep only zones belonging to the newest generated forecast.
      final generatedDates = zones
          .map((zone) => zone.generatedAt)
          .whereType<DateTime>()
          .toList();
      if (generatedDates.isNotEmpty) {
        final latestGeneratedAt = generatedDates.reduce(
          (latest, value) => value.isAfter(latest) ? value : latest,
        );
        zones = zones
            .where(
              (zone) =>
                  zone.generatedAt?.isAtSameMomentAs(latestGeneratedAt) ??
                  false,
            )
            .toList();
      }

      zones.sort((a, b) {
        const order = {'High': 0, 'Medium': 1, 'Low': 2};
        final byLevel = (order[a.level] ?? 3).compareTo(order[b.level] ?? 3);
        return byLevel != 0 ? byLevel : a.name.compareTo(b.name);
      });

      if (zones.isEmpty) {
        throw Exception('No campus forecast zones are currently available.');
      }

      // Save the successful result so the map can use it for the next seven days.
      await prefs.setString(
        _campusMapCacheKey,
        jsonEncode(zones.map((zone) => zone.toMap()).toList()),
      );
      await prefs.setInt(
        _campusMapLastFetchKey,
        DateTime.now().millisecondsSinceEpoch,
      );

      _applyCampusZones(zones);
    } catch (error) {
      // If the network is unavailable, keep displaying the last saved forecast.
      if (cachedZones.isNotEmpty) {
        _applyCampusZones(cachedZones);
        if (mounted) {
          setState(() {
            _campusMapError = 'Showing the previously saved forecast.';
          });
        }
        return;
      }

      if (!mounted) return;
      setState(() {
        _isLoadingCampusZones = false;
        _campusMapError = error.toString();
      });
    }
  }

  List<CampusIncidentZone> _readCachedCampusZones(SharedPreferences prefs) {
    final cachedJson = prefs.getString(_campusMapCacheKey);
    if (cachedJson == null || cachedJson.isEmpty) return [];

    try {
      final decoded = jsonDecode(cachedJson);
      if (decoded is! List) return [];

      return decoded
          .whereType<Map>()
          .map(
            (row) =>
                CampusIncidentZone.tryFromMap(Map<String, dynamic>.from(row)),
          )
          .whereType<CampusIncidentZone>()
          .toList();
    } catch (_) {
      return [];
    }
  }

  void _applyCampusZones(List<CampusIncidentZone> zones) {
    if (!mounted) return;

    final generatedDates = zones
        .map((zone) => zone.generatedAt)
        .whereType<DateTime>()
        .toList();

    setState(() {
      _campusZones = zones;
      _campusMapUpdatedAt = generatedDates.isEmpty
          ? null
          : generatedDates.reduce(
              (latest, value) => value.isAfter(latest) ? value : latest,
            );
      _isLoadingCampusZones = false;
      _campusMapError = null;
    });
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
      backgroundColor: AppColors.dashboardCanvas,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: _refreshDashboard,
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
    return Container(
      height: 205,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.dashboardPrimaryDark,
            AppColors.dashboardPrimary,
            Color(0xFF218B79),
          ],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30)),
        child: Stack(
          children: [
            Positioned(
              top: -95,
              right: -48,
              child: Container(
                width: 230,
                height: 230,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.075),
                    width: 30,
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -95,
              left: -55,
              child: Container(
                width: 190,
                height: 190,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.045),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.22),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.shield_rounded,
                              color: Color(0xFFE4F5EF),
                              size: 14,
                            ),
                            SizedBox(width: 7),
                            Text(
                              'IIUM CAMPUS SAFETY',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.9,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      Container(
                        width: 49,
                        height: 49,
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.16),
                              blurRadius: 14,
                              offset: const Offset(0, 5),
                            ),
                          ],
                        ),
                        child: ClipOval(
                          child: Image.asset(
                            'assets/images/SecureU_logo.jpg',
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) {
                              return const Icon(
                                Icons.shield_rounded,
                                color: AppColors.dashboardPrimary,
                                size: 27,
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 19),
                  const Text(
                    'Welcome back,',
                    style: TextStyle(
                      fontSize: 13,
                      color: Color(0xFFD5E8E2),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    _studentName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 24,
                      height: 1.12,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: -0.65,
                    ),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Your campus safety companion',
                    style: TextStyle(fontSize: 11, color: Color(0xFFD5E8E2)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------
  // 3D CAMPUS HERO
  // --------------------------------------------------

  Widget _buildCampusHeroCard() {
    return Container(
      height: 154,
      decoration: BoxDecoration(
        color: AppColors.dashboardMint,
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: const Color(0xFFD7EAE3)),
        boxShadow: [
          BoxShadow(
            color: AppColors.dashboardPrimaryDark.withValues(alpha: 0.075),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(17, 15, 0, 15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.8),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: const Text(
                      'IIUM GOMBAK',
                      style: TextStyle(
                        color: AppColors.dashboardPrimary,
                        fontSize: 8,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Your campus,\nsafer together.',
                    style: TextStyle(
                      color: AppColors.dashboardInk,
                      fontSize: 17,
                      height: 1.12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.35,
                    ),
                  ),
                  const SizedBox(height: 7),
                  const Text(
                    'Stay aware. Stay connected.',
                    style: TextStyle(
                      color: AppColors.dashboardMuted,
                      fontSize: 9,
                      height: 1.25,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            flex: 6,
            child: Padding(
              padding: const EdgeInsets.only(right: 3, top: 4, bottom: 4),
              child: Image.asset(
                'assets/images/SecureU_Campus_3D.png',
                fit: BoxFit.contain,
                alignment: Alignment.centerRight,
                errorBuilder: (context, error, stackTrace) {
                  return const Center(
                    child: Icon(
                      Icons.account_balance_rounded,
                      size: 76,
                      color: AppColors.dashboardPrimary,
                    ),
                  );
                },
              ),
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
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.dashboardSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.dashboardBorder),
        boxShadow: [
          BoxShadow(
            color: AppColors.dashboardPrimaryDark.withValues(alpha: 0.055),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            height: 50,
            width: 50,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFEAF7F2), Color(0xFFD5EDE4)],
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: AppColors.dashboardPrimary.withValues(alpha: 0.12),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: const Icon(
              Icons.assignment_turned_in_rounded,
              color: AppColors.dashboardPrimary,
              size: 26,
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
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: AppColors.dashboardMuted,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _isLoadingDashboard
                      ? '...'
                      : _dashboardError != null
                      ? '—'
                      : '$_totalCases',
                  style: const TextStyle(
                    fontSize: 28,
                    height: 1.05,
                    fontWeight: FontWeight.w800,
                    color: AppColors.dashboardInk,
                    letterSpacing: -0.8,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _dashboardError != null
                      ? 'Unable to load reports. Pull down to retry.'
                      : 'Your submitted incident reports',
                  style: const TextStyle(
                    fontSize: 10,
                    color: AppColors.dashboardMuted,
                  ),
                ),
              ],
            ),
          ),
          Container(
            height: 37,
            width: 37,
            decoration: BoxDecoration(
              color: AppColors.dashboardMint,
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.trending_up_rounded,
              color: AppColors.dashboardPrimary,
              size: 20,
            ),
          ),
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
    required String imageAsset,
    required IconData fallbackIcon,
    required VoidCallback onTap,
    bool highlighted = false,
  }) {
    final radius = BorderRadius.circular(15);
    // Green for Submit report (highlighted), red for Call OSEM.
    final tint = highlighted
        ? AppColors.dashboardMint
        : const Color(0xFFFBECEC);
    final accent = highlighted
        ? AppColors.dashboardPrimaryDark
        : const Color(0xFF8E1F1F);

    return Material(
      color: tint,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Image.asset(
                    imageAsset,
                    width: 40,
                    height: 40,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) =>
                        Icon(fallbackIcon, color: accent, size: 30),
                  ),
                  Icon(Icons.chevron_right_rounded, color: accent, size: 22),
                ],
              ),
              const SizedBox(height: 7),
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.dashboardInk,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  color: AppColors.dashboardMuted,
                  fontSize: 10.5,
                  height: 1.3,
                ),
              ),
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
      padding: const EdgeInsets.fromLTRB(18, 17, 18, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildCampusHeroCard(),

          const SizedBox(height: 14),

          _buildTotalCasesCard(),

          const SizedBox(height: 23),

          _buildSectionHeading(
            'Quick actions',
            'Everything you need, one tap away.',
          ),

          const SizedBox(height: 12),

          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: AppColors.dashboardSurface,
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x140D3D35),
                  blurRadius: 20,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            // Keeps both tiles the same height.
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _buildActionButton(
                      title: 'Submit report',
                      subtitle: 'Report an incident',
                      imageAsset: 'assets/images/secureu_report_3d.png',
                      fallbackIcon: Icons.edit_document,
                      highlighted: true,
                      onTap: () async {
                        await Navigator.pushNamed(
                          context,
                          AppRoutes.incidentReporting,
                        );
                        if (mounted) {
                          await _refreshDashboard();
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _buildActionButton(
                      title: 'Call OSEM',
                      subtitle: 'Contact campus security',
                      imageAsset: 'assets/images/secureu_call_3d.png',
                      fallbackIcon: Icons.phone_in_talk_rounded,
                      onTap: () => _callOsem(context),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),

          _buildSectionHeading(
            'Campus Safety Map',
            'Powered by ARIMA forecasting to provide insights into potential incident patterns across campus.',
          ),

          const SizedBox(height: 12),

          _buildRealCampusMap(),

          const SizedBox(height: 24),

          _buildSectionHeading(
            'Campus Announcements',
            'Important updates from OSEM.',
          ),

          const SizedBox(height: 12),

          _buildAnnouncementsCard(),

          const SizedBox(height: 24),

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

  Widget _buildAnnouncementsCard() {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(23),
      child: InkWell(
        onTap: () => Navigator.pushNamed(context, AppRoutes.announcements),
        borderRadius: BorderRadius.circular(23),
        child: Ink(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFEAF6F0), Color(0xFFF8F7EF)],
            ),
            borderRadius: BorderRadius.circular(23),
            border: Border.all(color: const Color(0xFFDCEBE3), width: 1),
            boxShadow: const [
              BoxShadow(
                color: Color(0x100D3D35),
                blurRadius: 17,
                offset: Offset(0, 7),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
            child: Row(
              children: [
                SizedBox(
                  width: 88,
                  height: 88,
                  child: Image.asset(
                    'assets/images/secureu_announcement_3d.png',
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) {
                      return const Icon(
                        Icons.campaign_rounded,
                        color: Color(0xFF966A16),
                        size: 42,
                      );
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD8EEE4),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'OSEM  •  CAMPUS NOTICE',
                          style: TextStyle(
                            color: AppColors.dashboardPrimaryDark,
                            fontSize: 8,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.45,
                          ),
                        ),
                      ),
                      const SizedBox(height: 7),
                      const Text(
                        'Campus Safety Updates',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.dashboardInk,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.1,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Stay informed about the latest campus notices and alerts.',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.dashboardMuted,
                          fontSize: 9.2,
                          height: 1.3,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 35,
                  height: 35,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.88),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFDCEBE3)),
                  ),
                  child: const Icon(
                    Icons.arrow_forward_rounded,
                    color: AppColors.dashboardPrimary,
                    size: 19,
                  ),
                ),
              ],
            ),
          ),
        ),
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
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: AppColors.dashboardInk,
            letterSpacing: -0.25,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: const TextStyle(fontSize: 11, color: AppColors.dashboardMuted),
        ),
      ],
    );
  }

  Future<void> _callOsem(BuildContext context) async {
    final Uri phoneUri = Uri(scheme: 'tel', path: '+60364215554');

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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 300,
          width: double.infinity,
          decoration: BoxDecoration(
            color: AppColors.dashboardSurface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.dashboardBorder),
            boxShadow: [
              BoxShadow(
                color: AppColors.dashboardPrimaryDark.withValues(alpha: 0.085),
                blurRadius: 20,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Positioned.fill(
                child: FlutterMap(
                  options: const MapOptions(
                    initialCenter: campusLocation,
                    initialZoom: 14.8,
                    minZoom: 12.5,
                    maxZoom: 19,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.secure_u',
                    ),
                    if (_campusZones.isNotEmpty)
                      MarkerLayer(
                        markers: _campusZones.map((zone) {
                          return Marker(
                            point: zone.point,
                            width: 30,
                            height: 30,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => _showCampusZoneDetails(zone),
                              child: Center(
                                child: Container(
                                  width: 19,
                                  height: 19,
                                  decoration: BoxDecoration(
                                    color: zone.color,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 2.5,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: 0.22,
                                        ),
                                        blurRadius: 5,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                  ],
                ),
              ),

              // Dashboard-style map heading.
              Positioned(
                top: 12,
                left: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Colors.white, Color(0xFFF0F8F5)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.dashboardBorder),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.dashboardPrimaryDark.withValues(
                          alpha: 0.10,
                        ),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.map_rounded,
                        color: AppColors.dashboardPrimary,
                        size: 17,
                      ),
                      SizedBox(width: 7),
                      Text(
                        'PREDICTED RISK ZONES',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.55,
                          color: AppColors.dashboardPrimaryDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Loading/error/empty-data message.
              if (_campusZones.isEmpty)
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 42,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.96),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.dashboardBorder),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _isLoadingCampusZones
                              ? Icons.hourglass_top_rounded
                              : Icons.info_outline_rounded,
                          color: AppColors.dashboardPrimary,
                          size: 17,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _isLoadingCampusZones
                                ? 'Loading campus forecast areas…'
                                : _campusMapError != null
                                ? 'Campus forecast data is unavailable. Please try refreshing.'
                                : 'No campus forecast data is available yet.',
                            style: const TextStyle(
                              color: AppColors.dashboardInk,
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (_campusMapError != null)
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 30,
                              minHeight: 30,
                            ),
                            onPressed: _loadCampusIncidentZones,
                            icon: const Icon(
                              Icons.refresh_rounded,
                              color: AppColors.dashboardPrimary,
                              size: 18,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

              // Data period label.
              Positioned(
                left: 12,
                bottom: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.96),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.dashboardBorder),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.dashboardPrimaryDark.withValues(
                          alpha: 0.10,
                        ),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.calendar_month_rounded,
                        color: AppColors.dashboardPrimary,
                        size: 14,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Next 30 days · ARIMA forecast',
                        style: const TextStyle(
                          fontSize: 8,
                          fontWeight: FontWeight.w700,
                          color: AppColors.dashboardInk,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Keep the required OpenStreetMap attribution visible.
              Positioned(
                bottom: 5,
                right: 7,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.90),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: const Text(
                    '© OpenStreetMap contributors',
                    style: TextStyle(fontSize: 7, color: Colors.black87),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 14,
          runSpacing: 9,
          children: [
            _buildMapLegendItem(const Color(0xFFD0362C), 'High predicted risk'),
            _buildMapLegendItem(
              const Color(0xFFE4A52F),
              'Moderate predicted risk',
            ),
            _buildMapLegendItem(const Color(0xFF269B72), 'Low predicted risk'),
          ],
        ),
        const SizedBox(height: 9),
        Text(
          _campusMapUpdatedAt == null
              ? 'Predicted risk levels are shown by campus area.'
              : 'Forecast generated ${_formatCampusMapDate(_campusMapUpdatedAt!)} · Predicted risk levels are shown by campus area.',
          style: const TextStyle(
            color: AppColors.dashboardMuted,
            fontSize: 9,
            height: 1.4,
          ),
        ),
      ],
    );
  }

  Widget _buildMapLegendItem(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            color: AppColors.dashboardMuted,
            fontSize: 9,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  String _formatCampusMapDate(DateTime date) {
    final local = date.toLocal();
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${local.day} ${months[local.month - 1]} ${local.year}';
  }

  void _showCampusZoneDetails(CampusIncidentZone zone) {
    final trend = zone.change == null
        ? 'A comparative forecast trend is not available for this area.'
        : zone.change! > 0
        ? 'Forecasted incident activity is ${zone.change}% higher than the previous 30-day period.'
        : zone.change! < 0
        ? 'Forecasted incident activity is ${zone.change!.abs()}% lower than the previous 30-day period.'
        : 'Forecasted incident activity is similar to the previous 30-day period.';

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: false,
      builder: (sheetContext) {
        return SafeArea(
          child: Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.dashboardBorder),
              boxShadow: [
                BoxShadow(
                  color: AppColors.dashboardPrimaryDark.withValues(alpha: 0.12),
                  blurRadius: 20,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        zone.name,
                        style: const TextStyle(
                          color: AppColors.dashboardInk,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(sheetContext),
                      icon: const Icon(Icons.close_rounded),
                      color: AppColors.dashboardMuted,
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: zone.color.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: zone.color.withValues(alpha: 0.30),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          color: zone.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Text(
                        zone.riskLabel,
                        style: TextStyle(
                          color: zone.color,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  trend,
                  style: const TextStyle(
                    color: AppColors.dashboardMuted,
                    fontSize: 11,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Powered by ARIMA forecasting to provide insights into potential incident patterns across campus.',
                  style: TextStyle(
                    color: AppColors.dashboardMuted,
                    fontSize: 10,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // --------------------------------------------------
  // OSEM INFORMATION
  // --------------------------------------------------

  Widget _buildOsemCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.dashboardSurface,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: AppColors.dashboardBorder),
        boxShadow: [
          BoxShadow(
            color: AppColors.dashboardPrimaryDark.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            height: 64,
            width: 64,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: AppColors.dashboardGoldLight,
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.dashboardGold.withValues(alpha: 0.35),
              ),
            ),
            child: ClipOval(
              child: Image.asset(
                'assets/images/Osem_Logo.jpg',
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) {
                  return const Icon(
                    Icons.shield_rounded,
                    color: AppColors.dashboardPrimary,
                    size: 34,
                  );
                },
              ),
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Office of Security Management',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.dashboardInk,
                  ),
                ),
                const SizedBox(height: 5),
                const Text(
                  'IIUM Auxiliary Police\n'
                  'International Islamic University Malaysia\n'
                  'Jalan Gombak, 53100 Kuala Lumpur',
                  style: TextStyle(
                    fontSize: 10,
                    height: 1.5,
                    color: AppColors.dashboardMuted,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.dashboardMint,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.phone_rounded,
                        size: 14,
                        color: AppColors.dashboardPrimary,
                      ),
                      SizedBox(width: 6),
                      Text(
                        '03-6421 5554',
                        style: TextStyle(
                          fontSize: 10.2,
                          fontWeight: FontWeight.w800,
                          color: AppColors.dashboardPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 5),
          Container(
            height: 34,
            width: 34,
            decoration: BoxDecoration(
              color: AppColors.dashboardMint,
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(
              Icons.verified_user_rounded,
              color: AppColors.dashboardPrimary,
              size: 18,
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
      height: 88,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: AppColors.dashboardSurface,
        boxShadow: [
          BoxShadow(
            color: AppColors.dashboardPrimaryDark.withValues(alpha: 0.09),
            blurRadius: 20,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Container(
            height: 62,
            decoration: BoxDecoration(
              color: AppColors.dashboardSurface,
              borderRadius: BorderRadius.circular(21),
              border: Border.all(color: AppColors.dashboardBorder),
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
                const SizedBox(width: 62),
                _navItem(
                  icon: Icons.notifications_none_rounded,
                  label: 'Alerts',
                  badgeCount: _unreadNotificationCount,
                  onTap: () async {
                    await Navigator.pushNamed(context, AppRoutes.notifications);
                    if (mounted) await _loadUnreadNotificationCount();
                  },
                ),
                _navItem(
                  icon: Icons.person_outline_rounded,
                  label: 'Profile',
                  onTap: () => Navigator.pushNamed(context, AppRoutes.profile),
                ),
              ],
            ),
          ),
          Positioned(
            top: -14,
            child: HoldToSosButton(onActivated: () => _showSosDialog(context)),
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
    int badgeCount = 0,
  }) {
    final itemColor = active
        ? AppColors.dashboardPrimary
        : AppColors.dashboardMuted;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(13),
      child: SizedBox(
        width: 57,
        height: 60,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(icon, size: 21, color: itemColor),
                if (badgeCount > 0)
                  Positioned(
                    top: -7,
                    right: -10,
                    child: _UnreadNotificationBadge(count: badgeCount),
                  ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 9,
                fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                color: itemColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UnreadNotificationBadge extends StatelessWidget {
  const _UnreadNotificationBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final label = count > 99 ? '99+' : count.toString();
    return Container(
      constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFE53945),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white, width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: Color(0x26000000),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 8,
          fontWeight: FontWeight.w800,
          height: 1,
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
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFF5361), Color(0xFFB00020), Color(0xFF7D0018)],
          ),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 4),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF8E001C).withValues(alpha: 0.34),
              blurRadius: 15,
              offset: const Offset(0, 7),
            ),
            BoxShadow(
              color: Colors.white.withValues(alpha: 0.35),
              blurRadius: 2,
              offset: const Offset(0, -1),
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
