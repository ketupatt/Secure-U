import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_colors.dart';
import '../../services/incident_service.dart';
import '../../widgets/auth_text_field.dart'; // showAuthSnack

class IncidentSuccessScreen extends StatefulWidget {
  final String caseId;

  /// Guests see "Done" instead of "Back to Dashboard".
  final bool isGuest;

  const IncidentSuccessScreen({
    super.key,
    required this.caseId,
    this.isGuest = false,
  });

  @override
  State<IncidentSuccessScreen> createState() => _IncidentSuccessScreenState();
}

class _IncidentSuccessScreenState extends State<IncidentSuccessScreen> {
  // Title, date and status are looked up from the saved report,
  // so the form screen does not have to pass them in.
  late final Future<IncidentReport?> _report = _load();

  Future<IncidentReport?> _load() async {
    try {
      final list = await IncidentService.instance.listMyReports();
      for (final r in list) {
        if (r.caseId == widget.caseId) return r;
      }
    } catch (_) {
      // The details are optional: the Case ID is still shown.
    }
    return null;
  }

  String _statusLabel(String s) => switch (s) {
    'submitted' || 'under_review' => 'In Progress',
    'resolved' => 'Resolved',
    'rejected' => 'Rejected',
    _ => s,
  };

  Color _statusColor(String s) => switch (s) {
    'resolved' => const Color(0xFF2E7D32),
    'rejected' => const Color(0xFFB00000),
    _ => const Color(0xFF6CC96B), // green dot for In Progress
  };

  /// SU-2026-00001 -> C01, SU-2026-00002 -> C02 ...
  String _displayId(String id) {
    final m = RegExp(r'(\d+)$').firstMatch(id);
    if (m == null) return id;
    return 'C${int.parse(m.group(1)!).toString().padLeft(2, '0')}';
  }

  /// 07/01/2024  11:15 AM  (day/month/year)
  String _formatDateTime(DateTime d) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final m = d.minute.toString().padLeft(2, '0');
    final ap = d.hour >= 12 ? 'PM' : 'AM';
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$dd/$mm/${d.year}  $h:$m $ap';
  }

  // Back to the first screen: the dashboard for students/staff,
  // the Login screen for guests.
  void _finish(BuildContext context) =>
      Navigator.of(context).popUntil((r) => r.isFirst);

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _finish(context);
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 96,
                  height: 96,
                  decoration: const BoxDecoration(
                    color: AppColors.teal,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check, size: 56, color: Colors.white),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Report Submitted',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: AppColors.teal,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Thank you for speaking up. Keep your Case ID so you can track this report.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, height: 1.4),
                ),
                const SizedBox(height: 24),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.teal),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Case ID',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.black54,
                                  ),
                                ),
                                Text(
                                  _displayId(widget.caseId),
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.copy, color: AppColors.teal),
                            tooltip: 'Copy',
                            onPressed: () {
                              Clipboard.setData(
                                ClipboardData(text: _displayId(widget.caseId)),
                              );
                              showAuthSnack(context, 'Case ID copied');
                            },
                          ),
                        ],
                      ),
                      FutureBuilder<IncidentReport?>(
                        future: _report,
                        builder: (context, snap) {
                          final r = snap.data;
                          if (r == null) return const SizedBox.shrink();
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Divider(
                                height: 16,
                                color: Color(0xFFD9D9D9),
                              ),
                              Text(
                                r.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _formatDateTime(r.incidentAt),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.black87,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      color: _statusColor(r.status),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _statusLabel(r.status),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Your incident report has been received and is now being '
                  'processed by the administrator.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, height: 1.4),
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    onPressed: () => _finish(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.gold,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: Text(widget.isGuest ? 'Done' : 'Back to Dashboard'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
