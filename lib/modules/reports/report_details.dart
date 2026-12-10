
import 'package:flutter/material.dart';

import 'incident_report.dart';

class ReportDetailsScreen extends StatelessWidget {
  const ReportDetailsScreen({
    super.key,
    required this.report,
  });

  final IncidentReport report;

  static const Color navy = Color(0xFF173B39);
  static const Color teal = Color(0xFF168F89);
  static const Color background = Color(0xFFF6F8F7);

  // CURRENT CASE PROGRESS

  int get progressIndex {
    switch (report.status) {
      case 'Under Review':
        return 1;
      case 'In Progress':
        return 2;
      case 'Resolved':
      case 'Closed':
        return 3;
      case 'Pending':
      default:
        return 0;
    }
  }

  Color get currentStatusColor {
    switch (report.status) {
      case 'Resolved':
        return const Color(0xFF1687C9);
      case 'In Progress':
        return const Color(0xFF24A967);
      case 'Under Review':
        return const Color(0xFF8B70C8);
      case 'Pending':
        return const Color(0xFFE7A52B);
      default:
        return Colors.grey;
    }
  }

  String formatDate(DateTime date) {
    const months = [
      'January', 'February', 'March', 'April',
      'May', 'June', 'July', 'August',
      'September', 'October', 'November', 'December',
    ];

    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour >= 12 ? 'PM' : 'AM';

    return '${date.day} ${months[date.month - 1]} '
        '${date.year} · $hour:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,

      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: navy,
        elevation: 0,
        title: const Text(
          'Report Details',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 19,
          ),
        ),
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            _buildCaseHeader(),

            const SizedBox(height: 25),

            _sectionTitle(
              'Incident Information',
              Icons.description_outlined,
            ),

            const SizedBox(height: 12),

            _buildInformationCard(),

            const SizedBox(height: 25),

            _sectionTitle(
              'Incident Description',
              Icons.article_outlined,
            ),

            const SizedBox(height: 12),

            _buildDescription(),

            const SizedBox(height: 25),

            _sectionTitle(
              'Evidence Submitted',
              Icons.attach_file,
            ),

            const SizedBox(height: 12),

            _buildEvidence(),

            const SizedBox(height: 25),

            _sectionTitle(
              'Case Progress',
              Icons.timeline,
            ),

            const SizedBox(height: 12),

            _buildTimeline(),

            const SizedBox(height: 22),

            _buildPrivacyNotice(),
          ],
        ),
      ),
    );
  }

  // CASE HEADER

  Widget _buildCaseHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFF209D96),
            Color(0xFF086C67),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'CASE IDENTIFICATION',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),

          const SizedBox(height: 10),

          Text(
            report.caseId,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 23,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 8,
            ),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.17),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: currentStatusColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  report.status,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // SECTION TITLE

  Widget _sectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(
          icon,
          color: teal,
          size: 21,
        ),
        const SizedBox(width: 9),
        Text(
          title,
          style: const TextStyle(
            color: navy,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      ],
    );
  }

  // INCIDENT INFORMATION

  Widget _buildInformationCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        children: [
          _infoRow('Report Title', report.title),
          _infoRow('Category', report.category),
          _infoRow('Location', report.location),
          _infoRow('Date & Time', formatDate(report.date)),
          _infoRow('Case ID', report.caseId),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.black54,
                fontSize: 12,
              ),
            ),
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: navy,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // INCIDENT DESCRIPTION

  Widget _buildDescription() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: _cardDecoration(),
      child: Text(
        report.description,
        style: const TextStyle(
          color: Color(0xFF455B59),
          fontSize: 13,
          height: 1.7,
        ),
      ),
    );
  }

  // EVIDENCE SECTION

  Widget _buildEvidence() {
    if (report.evidenceUrls.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: _cardDecoration(),
        child: Column(
          children: [
            Container(
              width: 55,
              height: 55,
              decoration: BoxDecoration(
                color: const Color(0xFFE2F3F0),
                borderRadius: BorderRadius.circular(15),
              ),
              child: const Icon(
                Icons.cloud_upload_outlined,
                color: teal,
                size: 29,
              ),
            ),

            const SizedBox(height: 12),

            const Text(
              'No Evidence Attached',
              style: TextStyle(
                color: navy,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),

            const SizedBox(height: 6),

            const Text(
              'No evidence files are available for this report.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.black54,
                fontSize: 11,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${report.evidenceUrls.length} attachment(s)',
            style: const TextStyle(
              color: navy,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),

          const SizedBox(height: 12),

          ...report.evidenceUrls.map((url) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  const Icon(
                    Icons.insert_drive_file_outlined,
                    color: teal,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      url.split('/').last,
                      style: const TextStyle(
                        color: navy,
                        fontSize: 12,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  // CASE TIMELINE

  Widget _buildTimeline() {
    final steps = [
      'Report Submitted',
      'Under Review',
      'In Progress',
      'Resolved',
    ];

    final descriptions = [
      'Your incident report has been received.',
      'OSEM is reviewing your submitted report.',
      'The case is currently being handled.',
      'The incident case has been resolved.',
    ];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _cardDecoration(),
      child: Column(
        children: List.generate(steps.length, (index) {
          final completed = index <= progressIndex;
          final isLast = index == steps.length - 1;

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  Container(
                    width: 27,
                    height: 27,
                    decoration: BoxDecoration(
                      color: completed
                          ? teal
                          : Colors.grey.shade200,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      completed
                          ? Icons.check
                          : Icons.circle_outlined,
                      color: completed
                          ? Colors.white
                          : Colors.grey,
                      size: 15,
                    ),
                  ),

                  if (!isLast)
                    Container(
                      width: 2,
                      height: 48,
                      color: index < progressIndex
                          ? teal
                          : Colors.grey.shade200,
                    ),
                ],
              ),

              const SizedBox(width: 13),

              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(
                    top: 3,
                    bottom: 20,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        steps[index],
                        style: TextStyle(
                          color: completed ? navy : Colors.grey,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 5),

                      Text(
                        descriptions[index],
                        style: const TextStyle(
                          color: Colors.black54,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  // PRIVACY NOTICE

  Widget _buildPrivacyNotice() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3DC),
        borderRadius: BorderRadius.circular(13),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline,
            color: Color(0xFFB78324),
            size: 20,
          ),

          SizedBox(width: 10),

          Expanded(
            child: Text(
              'Your report information is confidential. '
              'Only authorised personnel can access '
              'your submitted incident details.',
              style: TextStyle(
                color: Color(0xFF765A28),
                fontSize: 11,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // SHARED CARD DECORATION

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(
        color: Colors.grey.shade200,
      ),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.025),
          blurRadius: 8,
          offset: const Offset(0, 3),
        ),
      ],
    );
  }
}
