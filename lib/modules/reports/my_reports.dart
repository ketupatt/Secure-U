import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_routes.dart';
import '../../core/app_colors.dart';
import '../sos/sos_screen.dart';
import '../../core/incident_options.dart';
import '../../services/incident_service.dart' as incident_service;
import 'incident_report.dart';
import 'report_details.dart';

const Color _navy = Color(0xFF142D2C);
const Color _teal = Color(0xFF168F89);
const Color _gold = Color(0xFFDDAA24);

class MyReportsScreen extends StatefulWidget {
  const MyReportsScreen({super.key});

  @override
  State<MyReportsScreen> createState() => _MyReportsScreenState();
}

class _MyReportsScreenState extends State<MyReportsScreen> {
  final TextEditingController _searchController = TextEditingController();

  String selectedStatus = 'All';
  bool newestFirst = true;

  // Reports are loaded from Supabase instead of hardcoded sample data.
  List<IncidentReport> reports = [];
  bool _isLoading = true;
  String? _loadError;
  int _unreadNotificationCount = 0;
  RealtimeChannel? _notificationChannel;

  final List<String> statuses = [
    'All',
    'Pending',
    'Under Review',
    'In Progress',
    'Resolved',
    'Rejected',
  ];

  @override
  void initState() {
    super.initState();
    _loadReports();
    _loadUnreadNotificationCount();
    _subscribeToNotificationChanges();
  }

  Future<void> _loadReports() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _loadError = null;
      });
    }

    try {
      final databaseReports = await incident_service.IncidentService.instance
          .listMyReports();

      final loadedReports = databaseReports.map((record) {
        final caseId = record.caseId;
        final shortId = caseId.length > 4
            ? caseId.substring(caseId.length - 4)
            : caseId;

        return IncidentReport(
          id: shortId,
          caseId: caseId,
          title: record.title,
          category: _optionLabel(
            IncidentOptions.categories,
            record.categoryCode,
          ),
          description: record.description,
          location: _optionLabel(
            IncidentOptions.locations,
            record.locationCode,
          ),
          status: _displayStatus(record.status),
          date: record.incidentAt,
        );
      }).toList();

      if (!mounted) return;
      setState(() {
        reports = loadedReports;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = error.toString();
        _isLoading = false;
      });
    }
  }

  String _optionLabel(List<Option> options, String code) {
    for (final option in options) {
      if (option.code == code) return option.label;
    }
    return code.replaceAll('_', ' ');
  }

  String _displayStatus(String status) {
    final normalized = status
        .trim()
        .toLowerCase()
        .replaceAll('-', '_')
        .replaceAll(' ', '_');

    switch (normalized) {
      case 'submitted':
      case 'pending':
        return 'Pending';

      case 'under_review':
        return 'Under Review';

      case 'in_progress':
        return 'In Progress';

      case 'resolved':
      case 'closed':
        return 'Resolved';

      case 'rejected':
        return 'Rejected';

      default:
        return status.trim();
    }
  }

  @override
  void dispose() {
    final channel = _notificationChannel;
    if (channel != null) {
      unawaited(Supabase.instance.client.removeChannel(channel));
    }
    _searchController.dispose();
    super.dispose();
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
      // Keep the last known count if the notification query temporarily fails.
    }
  }

  void _subscribeToNotificationChanges() {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return;

    _notificationChannel = client
        .channel('secureu-reports-notification-badge-${user.id}')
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

  // SEARCH, FILTER AND SORT

  List<IncidentReport> get filteredReports {
    final query = _searchController.text.toLowerCase().trim();

    final result = reports.where((report) {
      final matchesStatus =
          selectedStatus == 'All' || report.status == selectedStatus;

      final matchesSearch =
          report.title.toLowerCase().contains(query) ||
          report.caseId.toLowerCase().contains(query) ||
          report.id.toLowerCase().contains(query) ||
          report.location.toLowerCase().contains(query);

      return matchesStatus && matchesSearch;
    }).toList();

    result.sort((a, b) {
      return newestFirst ? b.date.compareTo(a.date) : a.date.compareTo(b.date);
    });

    return result;
  }

  // DATE FORMAT

  String formatDate(DateTime date) {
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

    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;

    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour >= 12 ? 'PM' : 'AM';

    return '${date.day} ${months[date.month - 1]} '
        '${date.year} · $hour:$minute $period';
  }

  // STATUS COLOURS

  Color statusColor(String status) {
    switch (status) {
      case 'Resolved':
        return const Color(0xFF1687C9);
      case 'In Progress':
        return const Color(0xFF24A967);
      case 'Pending':
        return const Color(0xFFE7A52B);
      case 'Under Review':
        return const Color(0xFF8B70C8);
      case 'Rejected':
        return const Color(0xFFB00020);
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final visibleReports = filteredReports;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8F8),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildHeader(),

            Expanded(
              child: Column(
                children: [
                  _buildReportControls(visibleReports.length),

                  Expanded(
                    child: _isLoading
                        ? const Center(
                            child: CircularProgressIndicator(color: _teal),
                          )
                        : _loadError != null
                        ? _buildLoadError()
                        : visibleReports.isEmpty
                        ? _buildEmptyState()
                        : RefreshIndicator(
                            onRefresh: _loadReports,
                            color: _teal,
                            child: ListView.separated(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
                              itemCount: visibleReports.length,
                              separatorBuilder: (context, index) {
                                return const SizedBox(height: 12);
                              },
                              itemBuilder: (context, index) {
                                return _buildReportCard(visibleReports[index]);
                              },
                            ),
                          ),
                  ),
                ],
              ),
            ),

            _buildBottomNavigation(),
          ],
        ),
      ),
    );
  }

  // HEADER

  // HEADER

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1F4540), Color(0xFF33716A), Color(0xFF448A7C)],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: Stack(
        children: [
          // Decorative circles
          Positioned(
            top: -70,
            right: -50,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.07),
                  width: 30,
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -80,
            left: -50,
            child: Container(
              width: 180,
              height: 180,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.black.withValues(alpha: 0.07),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.25),
                        ),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.shield, color: Colors.white, size: 13),
                          SizedBox(width: 7),
                          Text(
                            'IIUM CAMPUS SAFETY',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ],
                      ),
                    ),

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
                              color: _teal,
                              size: 27,
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const Text(
                  'My Reports History',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Track the status of your reports',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(height: 16),
                Container(
                  height: 46,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(fontSize: 13),
                    decoration: InputDecoration(
                      hintText: 'Search by title or case ID',
                      hintStyle: const TextStyle(
                        color: Colors.grey,
                        fontSize: 12,
                      ),
                      prefixIcon: const Icon(
                        Icons.search,
                        color: Colors.grey,
                        size: 21,
                      ),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              onPressed: () {
                                _searchController.clear();
                                setState(() {});
                              },
                              icon: const Icon(
                                Icons.close,
                                color: Colors.grey,
                                size: 18,
                              ),
                            )
                          : null,
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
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

  // REPORT CONTROLS

  Widget _buildReportControls(int visibleCount) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Your Reports',
                style: TextStyle(
                  color: _navy,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
              Text(
                '$visibleCount reports',
                style: const TextStyle(color: Colors.black54, fontSize: 12),
              ),
            ],
          ),

          const SizedBox(height: 13),

          const Text(
            'Filter by status',
            style: TextStyle(
              fontSize: 11,
              color: Colors.black54,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 9),

          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: statuses.map((status) {
                final selected = selectedStatus == status;

                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(status),
                    selected: selected,
                    onSelected: (_) {
                      setState(() {
                        selectedStatus = status;
                      });
                    },
                    selectedColor: _teal,
                    backgroundColor: Colors.white,
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : _navy,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                    side: BorderSide(
                      color: selected ? _teal : Colors.grey.shade300,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    showCheckmark: false,
                  ),
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: 10),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Showing $visibleCount reports',
                style: const TextStyle(fontSize: 11, color: Colors.black54),
              ),

              InkWell(
                onTap: () {
                  setState(() {
                    newestFirst = !newestFirst;
                  });
                },
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.sort, size: 15, color: _teal),
                      const SizedBox(width: 6),
                      Text(
                        newestFirst ? 'Latest first' : 'Oldest first',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: _navy,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.keyboard_arrow_down,
                        size: 16,
                        color: _navy,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // REPORT CARD

  Widget _buildReportCard(IncidentReport report) {
    final color = statusColor(report.status);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ReportDetailsScreen(report: report),
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.grey.shade200),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 7,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 38,
                    width: 38,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: Color(0xFFDDF1EE),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      report.id,
                      style: const TextStyle(
                        color: _teal,
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                      ),
                    ),
                  ),

                  const SizedBox(width: 11),

                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        report.title,
                        style: const TextStyle(
                          color: _navy,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(width: 5),

                  _buildStatus(report.status, color),
                ],
              ),

              const SizedBox(height: 12),

              Padding(
                padding: const EdgeInsets.only(left: 49),
                child: Wrap(
                  spacing: 7,
                  runSpacing: 6,
                  children: [
                    _buildInfoTag(
                      Icons.calendar_today_outlined,
                      formatDate(report.date),
                    ),
                    _buildInfoTag(Icons.location_on_outlined, report.location),
                  ],
                ),
              ),

              const SizedBox(height: 13),

              Align(
                alignment: Alignment.centerRight,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: _gold,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'View Details',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(width: 5),
                      Icon(Icons.arrow_forward, color: Colors.white, size: 13),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatus(String status, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          status,
          style: TextStyle(
            fontSize: 10,
            color: color,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildInfoTag(IconData icon, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F6F6),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: Colors.black54),
          const SizedBox(width: 5),
          Text(
            value,
            style: const TextStyle(fontSize: 9, color: Colors.black87),
          ),
        ],
      ),
    );
  }

  // EMPTY STATE

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.folder_open_outlined,
              size: 60,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 14),
            const Text(
              'No reports found',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: _navy,
              ),
            ),
            const SizedBox(height: 7),
            const Text(
              'Try changing your search or status filter.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }

  // LOAD ERROR

  Widget _buildLoadError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_outlined,
              size: 54,
              color: Colors.grey.shade500,
            ),
            const SizedBox(height: 12),
            const Text(
              'Could not load your reports',
              style: TextStyle(
                color: _navy,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _loadError ?? 'Please check your connection and try again.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.black54, fontSize: 11),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadReports,
              style: ElevatedButton.styleFrom(
                backgroundColor: _teal,
                foregroundColor: Colors.white,
              ),
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }

  // BOTTOM NAVIGATION — matches the homepage navigation.
  Widget _buildBottomNavigation() {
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
                  onTap: () =>
                      Navigator.popUntil(context, (route) => route.isFirst),
                ),
                _navItem(
                  icon: Icons.description_outlined,
                  label: 'Reports',
                  active: true,
                  onTap: () {},
                ),
                const SizedBox(width: 62),
                _navItem(
                  icon: Icons.notifications_none_rounded,
                  label: 'Alerts',
                  active: false,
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
            child: _HoldToSosButton(onActivated: () => _showSosDialog(context)),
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

  void _showSosDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => const SosScreen(),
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

// Same four-second press-and-hold SOS control used on the homepage.
class _HoldToSosButton extends StatefulWidget {
  const _HoldToSosButton({required this.onActivated});

  final VoidCallback onActivated;

  @override
  State<_HoldToSosButton> createState() => _HoldToSosButtonState();
}

class _HoldToSosButtonState extends State<_HoldToSosButton> {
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
