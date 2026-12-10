
import 'package:flutter/material.dart';

import '../../core/app_routes.dart';
import '../dashboard/home_screen.dart';
import '../sos/sos_screen.dart';

const Color _navy = Color(0xFF142D2C);
const Color _teal = Color(0xFF168F89);
const Color _gold = Color(0xFFDDAA24);
const Color _background = Color(0xFFF7F8F8);

class MyReportsScreen extends StatefulWidget {
  const MyReportsScreen({super.key});

  @override
  State<MyReportsScreen> createState() => _MyReportsScreenState();
}

class _MyReportsScreenState extends State<MyReportsScreen> {
  final TextEditingController _searchController =
      TextEditingController();

  String selectedStatus = 'All';
  bool newestFirst = true;

  void _showSosDialog() {
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (context) => const SosScreen(),
  );
}

  final List<IncidentReport> reports = [
    IncidentReport(
      id: 'C01',
      caseId: 'SU-2026-001',
      title: 'My iPad Is Being Stolen',
      status: 'Resolved',
      date: DateTime(2026, 1, 7, 11, 15),
      location: 'Mahallah Aminah',
      description:
          'A student reported a stolen iPad within the residential area.',
    ),
    IncidentReport(
      id: 'C02',
      caseId: 'SU-2025-002',
      title: 'Suspicious Outsider',
      status: 'Resolved',
      date: DateTime(2025, 3, 20, 14, 0),
      location: 'Mahallah Aishah',
      description:
          'A suspicious individual was noticed around the residential area.',
    ),
    IncidentReport(
      id: 'C03',
      caseId: 'SU-2026-003',
      title: 'Unwanted Advances',
      status: 'In Progress',
      date: DateTime(2026, 1, 2, 10, 58),
      location: 'KENMS',
      description:
          'A student submitted a report regarding unwanted advances.',
    ),
    IncidentReport(
      id: 'C04',
      caseId: 'SU-2026-004',
      title: 'Mocking in Public',
      status: 'Pending',
      date: DateTime(2026, 5, 6, 9, 0),
      location: 'KAED',
      description:
          'A student reported an incident involving public mocking.',
    ),
  ];

  final List<String> statuses = [
    'All',
    'Pending',
    'In Progress',
    'Resolved',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // FILTER AND SEARCH REPORTS

  List<IncidentReport> get filteredReports {
    final query = _searchController.text.toLowerCase().trim();

    final result = reports.where((report) {
      final matchesStatus = selectedStatus == 'All' ||
          report.status == selectedStatus;

      final matchesSearch =
          report.title.toLowerCase().contains(query) ||
          report.caseId.toLowerCase().contains(query) ||
          report.id.toLowerCase().contains(query) ||
          report.location.toLowerCase().contains(query);

      return matchesStatus && matchesSearch;
    }).toList();

    result.sort((a, b) {
      return newestFirst
          ? b.date.compareTo(a.date)
          : a.date.compareTo(b.date);
    });

    return result;
  }

  // DATE FORMAT

  String formatDate(DateTime date) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr',
      'May', 'Jun', 'Jul', 'Aug',
      'Sep', 'Oct', 'Nov', 'Dec',
    ];

    final hour = date.hour % 12 == 0
        ? 12
        : date.hour % 12;

    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour >= 12 ? 'PM' : 'AM';

    return '${date.day} ${months[date.month - 1]} '
        '${date.year} · $hour:$minute $period';
  }

  Color statusColor(String status) {
    switch (status) {
      case 'Resolved':
        return const Color(0xFF1687C9);
      case 'In Progress':
        return const Color(0xFF24A967);
      case 'Pending':
        return const Color(0xFFE7A52B);
      default:
        return Colors.grey;
    }
  }

  // MAIN SCREEN

  @override
  Widget build(BuildContext context) {
    final visibleReports = filteredReports;

    return Scaffold(
      backgroundColor: _background,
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
                    child: visibleReports.isEmpty
                        ? _buildEmptyState()
                        : 
ListView.separated(
  padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
  itemCount: visibleReports.length,
  separatorBuilder: (context, index) {
    return const SizedBox(height: 12);
  },
  itemBuilder: (context, index) {
    return _buildReportCard(
      visibleReports[index],
    );
  },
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

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      color: Colors.black,
      padding: const EdgeInsets.fromLTRB(22, 25, 22, 23),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'My Reports History',
            style: TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 20),

          Container(
            height: 46,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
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
                contentPadding: const EdgeInsets.symmetric(
                  vertical: 12,
                ),
              ),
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
                style: const TextStyle(
                  color: Colors.black54,
                  fontSize: 12,
                ),
              ),
            ],
          ),

          const SizedBox(height: 13),

          // MOBILE-FRIENDLY STATUS FILTERS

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
                      color: selected
                          ? Colors.white
                          : _navy,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                    side: BorderSide(
                      color: selected
                          ? _teal
                          : Colors.grey.shade300,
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

          // SORTING

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Showing $visibleCount reports',
                style: const TextStyle(
                  fontSize: 11,
                  color: Colors.black54,
                ),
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
                    border: Border.all(
                      color: Colors.grey.shade300,
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.sort,
                        size: 15,
                        color: _teal,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        newestFirst
                            ? 'Latest first'
                            : 'Oldest first',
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
              builder: (_) => ReportDetailScreen(
                report: report,
                formattedDate: formatDate(report.date),
                statusColor: color,
              ),
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: Colors.grey.shade200,
            ),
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
                    _buildInfoTag(
                      Icons.location_on_outlined,
                      report.location,
                    ),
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
                      Icon(
                        Icons.arrow_forward,
                        color: Colors.white,
                        size: 13,
                      ),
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
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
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
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F6F6),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 11,
            color: Colors.black54,
          ),
          const SizedBox(width: 5),
          Text(
            value,
            style: const TextStyle(
              fontSize: 9,
              color: Colors.black87,
            ),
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
              style: TextStyle(
                fontSize: 12,
                color: Colors.black54,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // BOTTOM NAVIGATION

  Widget _buildBottomNavigation() {
    return Container(
      height: 72,
      padding: const EdgeInsets.fromLTRB(9, 7, 9, 9),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 10,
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
              color: _gold,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _navItem(
                  Icons.home_rounded,
                  'Home',
                  () => Navigator.popUntil(
                    context,
                    (route) => route.isFirst,
                  ),
                ),
                _navItem(
                  Icons.description,
                  'Reports',
                  () {},
                  active: true,
                ),
                const SizedBox(width: 55),
                _navItem(
                  Icons.person_outline,
                  'Profile',
                  () => Navigator.pushNamed(
                    context,
                    AppRoutes.profile,
                  ),
                ),
                _navItem(
                  Icons.notifications_none,
                  'Alerts',
                  () => Navigator.pushNamed(
                    context,
                    AppRoutes.notifications,
                  ),
                ),
              ],
            ),
          ),

         
Positioned(
  top: -12,
  child: HoldToSosButton(
    onActivated: _showSosDialog,
  ),
),

        ],
      ),
    );
  }

  Widget _navItem(
    IconData icon,
    String label,
    VoidCallback onTap, {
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
              color: active ? _navy : Colors.white,
              size: 21,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                color: active ? _navy : Colors.white,
                fontSize: 9,
                fontWeight: active
                    ? FontWeight.bold
                    : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --------------------------------------------------
// REPORT MODEL
// --------------------------------------------------

class IncidentReport {
  final String id;
  final String caseId;
  final String title;
  final String status;
  final DateTime date;
  final String location;
  final String description;

  const IncidentReport({
    required this.id,
    required this.caseId,
    required this.title,
    required this.status,
    required this.date,
    required this.location,
    required this.description,
  });
}

// --------------------------------------------------
// REPORT DETAILS SCREEN
// --------------------------------------------------

class ReportDetailScreen extends StatelessWidget {
  const ReportDetailScreen({
    super.key,
    required this.report,
    required this.formattedDate,
    required this.statusColor,
  });

  final IncidentReport report;
  final String formattedDate;
  final Color statusColor;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text(
          'Report Details',
          style: TextStyle(fontSize: 18),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(15),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'CASE IDENTIFICATION',
                    style: TextStyle(
                      color: Colors.black54,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    report.caseId,
                    style: const TextStyle(
                      color: _navy,
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    report.title,
                    style: const TextStyle(
                      color: _navy,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Text(
                        'Current status: ',
                        style: TextStyle(fontSize: 12),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Text(
                          report.status,
                          style: TextStyle(
                            color: statusColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            _detailSection(
              'Incident Information',
              [
                _detailRow('Case ID', report.caseId),
                _detailRow('Category', report.title),
                _detailRow('Location', report.location),
                _detailRow('Submitted', formattedDate),
              ],
            ),

            const SizedBox(height: 16),

            _detailSection(
              'Incident Description',
              [
                Text(
                  report.description,
                  style: const TextStyle(
                    color: Colors.black87,
                    fontSize: 13,
                    height: 1.6,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 18),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF3D8),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'This is sample report information for the prototype. '
                'Actual case updates will appear after Firebase integration.',
                style: TextStyle(
                  fontSize: 11,
                  height: 1.5,
                  color: Colors.black87,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailSection(String title, List<Widget> children) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: _navy,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 95,
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.black54,
                fontSize: 12,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: _navy,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
