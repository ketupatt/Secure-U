import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'incident_report.dart';

class ReportDetailsScreen extends StatefulWidget {
  const ReportDetailsScreen({super.key, required this.report});

  final IncidentReport report;

  @override
  State<ReportDetailsScreen> createState() => _ReportDetailsScreenState();
}

class _ReportDetailsScreenState extends State<ReportDetailsScreen> {
  late Future<List<_EvidenceAttachment>> _evidenceFuture;

  static const String _evidenceBucket = 'incident-evidence';
  static const int _signedUrlLifetimeSeconds = 15 * 60;

  @override
  void initState() {
    super.initState();
    _evidenceFuture = _loadEvidence();
  }

  @override
  void didUpdateWidget(covariant ReportDetailsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.report.caseId != widget.report.caseId) {
      _evidenceFuture = _loadEvidence();
    }
  }

  Future<void> _reloadEvidence() async {
    setState(() {
      _evidenceFuture = _loadEvidence();
    });
  }

  Future<List<_EvidenceAttachment>> _loadEvidence() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;

    if (user == null) {
      throw StateError('Please sign in to view report evidence.');
    }

    // Resolve the database UUID from the human-readable case ID.
    // This avoids changing the existing My Reports model or navigation.
    final reportRow = await client
        .from('incident_reports')
        .select('id')
        .eq('case_id', widget.report.caseId)
        .eq('user_id', user.id)
        .maybeSingle();

    if (reportRow == null) {
      throw StateError(
        'This report could not be found, or you do not have permission to view it.',
      );
    }

    final reportUuid = reportRow['id'] as String;

    final rows = await client
        .from('incident_evidence')
        .select('file_name, kind, storage_path, size_bytes')
        .eq('report_id', reportUuid);

    final evidence = <_EvidenceAttachment>[];

    for (final row in rows) {
      final storagePath = row['storage_path'] as String;
      final signedUrl = await client.storage
          .from(_evidenceBucket)
          .createSignedUrl(storagePath, _signedUrlLifetimeSeconds);

      evidence.add(
        _EvidenceAttachment(
          fileName: row['file_name'] as String,
          kind: (row['kind'] as String?) ?? 'file',
          storagePath: storagePath,
          sizeBytes: (row['size_bytes'] as num?)?.toInt() ?? 0,
          signedUrl: signedUrl,
        ),
      );
    }

    return evidence;
  }

  Future<void> _openEvidence(_EvidenceAttachment item) async {
    try {
      // Generate a fresh URL when opening, so an older preview URL
      // expiring does not prevent the user from opening the attachment.
      final freshUrl = await Supabase.instance.client.storage
          .from(_evidenceBucket)
          .createSignedUrl(item.storagePath, _signedUrlLifetimeSeconds);

      final opened = await launchUrl(
        Uri.parse(freshUrl),
        mode: LaunchMode.externalApplication,
      );

      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open this attachment. Please try again.'),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not access this attachment. Please try again.',
            ),
          ),
        );
      }
    }
  }

  bool _isImage(_EvidenceAttachment item) {
    final name = item.fileName.toLowerCase();
    return item.kind.toLowerCase() == 'photo' ||
        name.endsWith('.jpg') ||
        name.endsWith('.jpeg') ||
        name.endsWith('.png') ||
        name.endsWith('.webp') ||
        name.endsWith('.gif') ||
        name.endsWith('.heic');
  }

  bool _isPdf(_EvidenceAttachment item) {
    return item.fileName.toLowerCase().endsWith('.pdf');
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  static const Color navy = Color(0xFF173B39);
  static const Color teal = Color(0xFF168F89);
  static const Color background = Color(0xFFF6F8F7);

  // CURRENT CASE PROGRESS

 
String get normalizedStatus => widget.report.status
    .trim()
    .toLowerCase()
    .replaceAll('_', ' ')
    .replaceAll('-', ' ');

int get progressIndex {
  switch (normalizedStatus) {
    case 'under review':
      return 1;

    case 'in progress':
      return 2;

    case 'resolved':
    case 'closed':
      return 3;

    case 'pending':
    case 'submitted':
    default:
      return 0;
  }
}

Color get currentStatusColor {
  switch (normalizedStatus) {
    case 'resolved':
    case 'closed':
      return const Color(0xFF1687C9);

    case 'in progress':
      return const Color(0xFF24A967);

    case 'under review':
      return const Color(0xFF8B70C8);

    case 'rejected':
      return const Color(0xFFB00020);

    case 'pending':
    case 'submitted':
      return const Color(0xFFE7A52B);

    default:
      return Colors.grey;
  }
}


  String formatDate(DateTime date) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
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
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 19),
        ),
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildCaseHeader(),

            const SizedBox(height: 25),

            _sectionTitle('Incident Information', Icons.description_outlined),

            const SizedBox(height: 12),

            _buildInformationCard(),

            const SizedBox(height: 25),

            _sectionTitle('Incident Description', Icons.article_outlined),

            const SizedBox(height: 12),

            _buildDescription(),

            const SizedBox(height: 25),

            _sectionTitle('Evidence Submitted', Icons.attach_file),

            const SizedBox(height: 12),

            _buildEvidence(),

            const SizedBox(height: 25),

            _sectionTitle('Case Progress', Icons.timeline),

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
          colors: [Color(0xFF209D96), Color(0xFF086C67)],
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
            widget.report.caseId,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 23,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                  widget.report.status,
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
        Icon(icon, color: teal, size: 21),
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
          _infoRow('Report Title', widget.report.title),
          _infoRow('Category', widget.report.category),
          _infoRow('Location', widget.report.location),
          _infoRow('Date & Time', formatDate(widget.report.date)),
          _infoRow('Case ID', widget.report.caseId),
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
              style: const TextStyle(color: Colors.black54, fontSize: 12),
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
        widget.report.description,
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
    return FutureBuilder<List<_EvidenceAttachment>>(
      future: _evidenceFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: _cardDecoration(),
            child: const Column(
              children: [
                SizedBox(
                  width: 25,
                  height: 25,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: teal,
                  ),
                ),
                SizedBox(height: 12),
                Text(
                  'Loading evidence...',
                  style: TextStyle(color: Colors.black54, fontSize: 12),
                ),
              ],
            ),
          );
        }

        if (snapshot.hasError) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: _cardDecoration(),
            child: Column(
              children: [
                const Icon(
                  Icons.cloud_off_outlined,
                  color: Colors.redAccent,
                  size: 30,
                ),
                const SizedBox(height: 9),
                const Text(
                  'Could not load evidence',
                  style: TextStyle(
                    color: navy,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Please check your connection and access permissions.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.black54, fontSize: 11),
                ),
                const SizedBox(height: 10),
                TextButton.icon(
                  onPressed: _reloadEvidence,
                  icon: const Icon(Icons.refresh, size: 17),
                  label: const Text('Try again'),
                ),
              ],
            ),
          );
        }

        final evidence = snapshot.data ?? const <_EvidenceAttachment>[];

        if (evidence.isEmpty) {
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
                  style: TextStyle(color: Colors.black54, fontSize: 11),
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
                '${evidence.length} attachment(s)',
                style: const TextStyle(
                  color: navy,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 12),
              ...evidence.map(_buildEvidenceItem),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEvidenceItem(_EvidenceAttachment item) {
    final isImage = _isImage(item);
    final isPdf = _isPdf(item);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAF9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isImage) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: InkWell(
                onTap: () => _openEvidence(item),
                child: SizedBox(
                  width: double.infinity,
                  height: 190,
                  child: Image.network(
                    item.signedUrl,
                    fit: BoxFit.cover,
                    loadingBuilder: (context, child, progress) {
                      if (progress == null) return child;
                      return const Center(
                        child: CircularProgressIndicator(
                          color: teal,
                          strokeWidth: 2,
                        ),
                      );
                    },
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        color: const Color(0xFFEAF2F0),
                        alignment: Alignment.center,
                        child: const Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.broken_image_outlined,
                              color: teal,
                              size: 34,
                            ),
                            SizedBox(height: 6),
                            Text(
                              'Preview unavailable',
                              style: TextStyle(
                                color: Colors.black54,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          Row(
            children: [
              Icon(
                isImage
                    ? Icons.image_outlined
                    : isPdf
                    ? Icons.picture_as_pdf_outlined
                    : Icons.insert_drive_file_outlined,
                color: isPdf ? const Color(0xFFD65B55) : teal,
                size: 25,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.fileName,
                      style: const TextStyle(
                        color: navy,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${isPdf
                          ? 'PDF document'
                          : isImage
                          ? 'Photo'
                          : 'File'}'
                      ' · ${_formatFileSize(item.sizeBytes)}',
                      style: const TextStyle(
                        color: Colors.black54,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: isPdf ? 'Open PDF' : 'Open attachment',
                onPressed: () => _openEvidence(item),
                icon: const Icon(Icons.open_in_new, color: teal, size: 20),
              ),
            ],
          ),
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
                      color: completed ? teal : Colors.grey.shade200,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      completed ? Icons.check : Icons.circle_outlined,
                      color: completed ? Colors.white : Colors.grey,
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
                  padding: const EdgeInsets.only(top: 3, bottom: 20),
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
          Icon(Icons.info_outline, color: Color(0xFFB78324), size: 20),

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
      border: Border.all(color: Colors.grey.shade200),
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

class _EvidenceAttachment {
  final String fileName;
  final String kind;
  final String storagePath;
  final int sizeBytes;
  final String signedUrl;

  const _EvidenceAttachment({
    required this.fileName,
    required this.kind,
    required this.storagePath,
    required this.sizeBytes,
    required this.signedUrl,
  });
}
