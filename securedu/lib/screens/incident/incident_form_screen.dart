import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/app_colors.dart';
import '../../core/incident_options.dart';
import '../../services/auth_service.dart';
import '../../services/incident_service.dart';
import '../../widgets/auth_text_field.dart'; // showAuthSnack, Validators
import '../../widgets/incident_widgets.dart';
import 'incident_success_screen.dart';

enum _Source { library, file, audio, camera }

class IncidentFormScreen extends StatefulWidget {
  /// true when opened from "Report as a guest" on the Login screen.
  final bool guest;
  const IncidentFormScreen({super.key, this.guest = false});

  /// DASHBOARD HOOK: call this from any button on the Student Dashboard.
  ///   onPressed: () => IncidentFormScreen.open(context)
  static Future<void> open(BuildContext context, {bool guest = false}) {
    return Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => IncidentFormScreen(guest: guest)));
  }

  @override
  State<IncidentFormScreen> createState() => _IncidentFormScreenState();
}

class _IncidentFormScreenState extends State<IncidentFormScreen> {
  final _form1 = GlobalKey<FormState>();
  final _form2 = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _time = TextEditingController();
  final _contactName = TextEditingController(); // guests only
  final _contactEmail = TextEditingController(); // guests only

  int _step = 0; // 0, 1, 2 = Part 1, 2, 3
  bool _submitting = false;

  // Part 1
  String? _categoryCode;
  String? _locationCode;
  String? _categoryError;
  String? _locationError;

  // Part 2
  int? _month;
  int? _day;
  int? _year;
  String _period = 'AM';
  String? _dateError;

  // Part 3
  final List<EvidenceFile> _evidence = [];

  static const _fileExtensions = [
    'pdf',
    'jpg',
    'jpeg',
    'png',
    'mp3',
    'm4a',
    'wav',
    'aac',
    'mp4',
  ];

  bool get _isGuest => widget.guest || AuthService.instance.isGuest;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _time.dispose();
    _contactName.dispose();
    _contactEmail.dispose();
    super.dispose();
  }

  String? _blankToNull(String s) {
    final t = s.trim();
    return t.isEmpty ? null : t;
  }

  // ───────────────────────── Part 1 → 2 ─────────────────────────

  void _nextFromStep1() {
    FocusScope.of(context).unfocus();
    final textOk = _form1.currentState!.validate();
    setState(() {
      _categoryError = _categoryCode == null
          ? 'Please select a category'
          : null;
      _locationError = _locationCode == null
          ? 'Please select a location'
          : null;
    });
    if (!textOk || _categoryCode == null || _locationCode == null) return;
    setState(() => _step = 1);
  }

  // ───────────────────────── Part 2 → 3 ─────────────────────────

  /// "11:15" + AM/PM -> TimeOfDay (24h). Null if the text is not a valid time.
  TimeOfDay? _parseTime(String text) {
    final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(text.trim());
    if (m == null) return null;
    var h = int.parse(m.group(1)!);
    final min = int.parse(m.group(2)!);
    if (h < 1 || h > 12 || min > 59) return null;
    if (_period == 'AM' && h == 12) h = 0;
    if (_period == 'PM' && h != 12) h += 12;
    return TimeOfDay(hour: h, minute: min);
  }

  DateTime? _incidentAt() {
    final t = _parseTime(_time.text);
    if (_year == null || _month == null || _day == null || t == null) {
      return null;
    }
    return DateTime(_year!, _month!, _day!, t.hour, t.minute);
  }

  String? _dateTimeError() {
    if (_month == null || _day == null || _year == null) {
      return 'Please select the incident date';
    }
    final at = _incidentAt();
    if (at != null && at.isAfter(DateTime.now())) {
      return 'The incident date/time cannot be in the future';
    }
    return null;
  }

  void _nextFromStep2() {
    FocusScope.of(context).unfocus();
    final textOk = _form2.currentState!.validate();
    final dateError = _dateTimeError();
    setState(() => _dateError = dateError);
    if (!textOk || dateError != null) return;
    setState(() => _step = 2);
  }

  void _onMonth(int? v) => setState(() {
    _month = v;
    // Keep the chosen day unless it does not exist in the new month
    // (for example 31 in April), then ask again.
    if (_day != null && _day! > IncidentOptions.daysInMonth(_month, _year)) {
      _day = null;
    }
    _dateError = null;
  });

  void _onYear(int? v) => setState(() {
    _year = v;
    if (_day != null && _day! > IncidentOptions.daysInMonth(_month, _year)) {
      _day = null;
    }
    _dateError = null;
  });

  // ───────────────────────── Part 3: evidence ─────────────────────────

  void _addFile(EvidenceFile f) {
    if (!mounted) return;
    if (f.sizeBytes > kMaxEvidenceBytes) {
      showAuthSnack(context, '${f.name} is larger than 30 MB.', error: true);
      return;
    }
    if (_evidence.length >= kMaxEvidenceFiles) {
      showAuthSnack(
        context,
        'You can attach up to $kMaxEvidenceFiles files.',
        error: true,
      );
      return;
    }
    setState(() => _evidence.add(f));
  }

  Future<void> _pick(_Source source) async {
    try {
      if (source == _Source.camera) {
        final shot = await ImagePicker().pickImage(
          source: ImageSource.camera,
          imageQuality: 85,
        );
        if (shot == null) return;
        _addFile(
          EvidenceFile(
            name: shot.name,
            bytes: await shot.readAsBytes(),
            kind: EvidenceKind.photo,
          ),
        );
        return;
      }

      final kind = switch (source) {
        _Source.library => EvidenceKind.photo,
        _Source.audio => EvidenceKind.audio,
        _ => EvidenceKind.file,
      };
      final type = switch (source) {
        _Source.library => FileType.image,
        _Source.audio => FileType.audio,
        _ => FileType.custom, // "Upload File": only the safe types below
      };

      final result = await FilePicker.platform.pickFiles(
        type: type,
        allowedExtensions: type == FileType.custom ? _fileExtensions : null,
        allowMultiple: true,
        withData: true,
      );
      if (result == null) return;
      for (final f in result.files) {
        final bytes = f.bytes;
        if (bytes == null) continue;
        _addFile(EvidenceFile(name: f.name, bytes: bytes, kind: kind));
      }
    } catch (_) {
      if (mounted) {
        showAuthSnack(
          context,
          'Could not open the picker. Please try again.',
          error: true,
        );
      }
    }
  }

  // ───────────────────────── submit / cancel ─────────────────────────

  Future<void> _submit() async {
    final at = _incidentAt();
    if (_categoryCode == null || _locationCode == null || at == null) return;

    setState(() => _submitting = true);
    try {
      final caseId = await IncidentService.instance.submit(
        IncidentDraft(
          title: _title.text.trim(),
          categoryCode: _categoryCode!,
          locationCode: _locationCode!,
          description: _description.text.trim(),
          incidentAt: at,
          evidence: List.of(_evidence),
          contactName: _isGuest ? _blankToNull(_contactName.text) : null,
          contactEmail: _isGuest ? _blankToNull(_contactEmail.text) : null,
        ),
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) =>
              IncidentSuccessScreen(caseId: caseId, isGuest: _isGuest),
        ),
      );
    } catch (e) {
      if (mounted) {
        // Shows rules enforced by the database (e.g. "too many reports"),
        // "no internet", or a generic message.
        showAuthSnack(context, AuthService.friendlyError(e), error: true);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _confirmCancel() async {
    final discard = await showDialog<bool>(
      context: context,
      barrierColor: const Color(0x99D9D9D9),
      builder: (_) => const _DiscardDialog(),
    );
    if (discard == true && mounted) Navigator.of(context).pop();
  }

  // ───────────────────────── Part 1 UI ─────────────────────────

  Widget _stepOne() {
    return Form(
      key: _form1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FieldLabel('Title'),
          TextFormField(
            controller: _title,
            textInputAction: TextInputAction.next,
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: [LengthLimitingTextInputFormatter(80)],
            style: const TextStyle(fontSize: 12),
            decoration: incidentDecoration(hint: 'Max. 80 characters'),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Title is required' : null,
          ),
          const SizedBox(height: 18),
          const FieldLabel('Category'),
          IncidentDropdown<String>(
            hint: 'Select Category',
            value: _categoryCode,
            items: [for (final o in IncidentOptions.categories) o.code],
            labelOf: (c) =>
                IncidentOptions.labelFor(IncidentOptions.categories, c),
            errorText: _categoryError,
            onChanged: (v) => setState(() {
              _categoryCode = v;
              _categoryError = null;
            }),
          ),
          const SizedBox(height: 18),
          const FieldLabel('Location'),
          IncidentDropdown<String>(
            hint: 'Select Location',
            value: _locationCode,
            items: [for (final o in IncidentOptions.locations) o.code],
            labelOf: (c) =>
                IncidentOptions.labelFor(IncidentOptions.locations, c),
            errorText: _locationError,
            onChanged: (v) => setState(() {
              _locationCode = v;
              _locationError = null;
            }),
          ),
          if (_isGuest) ...[
            const SizedBox(height: 24),
            const Text(
              'Contact details are optional. Add an email if you want to '
              'receive updates about this report.',
              style: TextStyle(fontSize: 11, color: Colors.black54),
            ),
            const SizedBox(height: 12),
            const FieldLabel('Your name (optional)'),
            TextFormField(
              controller: _contactName,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              style: const TextStyle(fontSize: 12),
              decoration: incidentDecoration(hint: 'Enter your name'),
            ),
            const SizedBox(height: 18),
            const FieldLabel('Your email (to receive updates)'),
            TextFormField(
              controller: _contactEmail,
              keyboardType: TextInputType.emailAddress,
              style: const TextStyle(fontSize: 12),
              decoration: incidentDecoration(hint: 'Optional'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? null : Validators.email(v),
            ),
          ],
        ],
      ),
    );
  }

  // ───────────────────────── Part 2 UI ─────────────────────────

  Widget _stepTwo() {
    final dayCount = IncidentOptions.daysInMonth(_month, _year);
    final dateHasError = _dateError != null;

    return Form(
      key: _form2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FieldLabel('Description'),
          TextFormField(
            controller: _description,
            minLines: 4,
            maxLines: 6,
            maxLength: 1000,
            textCapitalization: TextCapitalization.sentences,
            style: const TextStyle(fontSize: 12),
            decoration: incidentDecoration(
              hint: 'Write the incident description...',
            ),
            validator: (v) {
              final t = (v ?? '').trim();
              if (t.isEmpty) return 'Description is required';
              if (t.length < 10) {
                return 'Please describe what happened in more detail';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          const FieldLabel('Date'),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: IncidentDropdown<int>(
                  hint: 'Day',
                  value: _day,
                  items: [for (var d = 1; d <= dayCount; d++) d],
                  labelOf: (d) => '$d',
                  error: dateHasError && _day == null,
                  onChanged: (v) => setState(() {
                    _day = v;
                    _dateError = null;
                  }),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: IncidentDropdown<int>(
                  hint: 'Month',
                  value: _month,
                  items: IncidentOptions.monthNumbers,
                  labelOf: IncidentOptions.monthLabel,
                  error: dateHasError && _month == null,
                  onChanged: _onMonth,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: IncidentDropdown<int>(
                  hint: 'Year',
                  value: _year,
                  items: IncidentOptions.years,
                  labelOf: (y) => '$y',
                  error: dateHasError && _year == null,
                  onChanged: _onYear,
                ),
              ),
            ],
          ),
          if (_dateError != null)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Text(
                _dateError!,
                style: const TextStyle(fontSize: 11, color: AppColors.danger),
              ),
            ),
          const SizedBox(height: 18),
          const FieldLabel('Time'),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextFormField(
                  controller: _time,
                  keyboardType: TextInputType.datetime,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9:]')),
                    LengthLimitingTextInputFormatter(5),
                  ],
                  style: const TextStyle(fontSize: 12),
                  decoration: incidentDecoration(
                    hint: 'Enter Time (e.g. 11:15)',
                  ),
                  validator: (v) => _parseTime(v ?? '') == null
                      ? 'Enter a time like 11:15'
                      : null,
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 92,
                child: IncidentDropdown<String>(
                  hint: 'AM',
                  value: _period,
                  items: const ['AM', 'PM'],
                  labelOf: (s) => s,
                  onChanged: (v) => setState(() {
                    _period = v ?? 'AM';
                    _dateError = null;
                  }),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ───────────────────────── Part 3 UI ─────────────────────────

  Widget _stepThree() {
    return Column(
      children: [
        PopupMenuButton<_Source>(
          tooltip: '',
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          onSelected: _pick,
          itemBuilder: (_) => const [
            PopupMenuItem(value: _Source.library, child: Text('Photo Library')),
            PopupMenuItem(value: _Source.file, child: Text('Upload File')),
            PopupMenuItem(value: _Source.audio, child: Text('Upload Audio')),
            PopupMenuItem(value: _Source.camera, child: Text('Take a Picture')),
          ],
          child: const DashedBorder(
            child: SizedBox(
              height: 190,
              width: double.infinity,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.cloud_upload_outlined,
                    size: 56,
                    color: AppColors.teal,
                  ),
                  SizedBox(height: 10),
                  Text(
                    'Tap to upload evidence',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  SizedBox(height: 2),
                  Text(
                    '(max. 30 MB)',
                    style: TextStyle(fontSize: 10, color: Colors.black54),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Evidence is optional. You can attach up to 5 files.',
          style: TextStyle(fontSize: 11, color: Colors.black54),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < _evidence.length; i++)
          _EvidenceTile(
            file: _evidence[i],
            onRemove: () => setState(() => _evidence.removeAt(i)),
          ),
      ],
    );
  }

  // ───────────────────────── buttons ─────────────────────────

  Widget _filledButton(
    String label,
    Color color,
    VoidCallback? onPressed, {
    bool loading = false,
  }) {
    return SizedBox(
      height: 44,
      width: double.infinity,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(44),
          elevation: 3,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        child: loading
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: Colors.white,
                ),
              )
            : Text(label),
      ),
    );
  }

  Widget _buttons() {
    if (_step < 2) {
      return _filledButton(
        'Next',
        AppColors.teal,
        _step == 0 ? _nextFromStep1 : _nextFromStep2,
      );
    }
    return Column(
      children: [
        _filledButton(
          'Submit',
          AppColors.gold,
          _submitting ? null : _submit,
          loading: _submitting,
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 44,
          width: double.infinity,
          child: OutlinedButton(
            onPressed: _submitting ? null : _confirmCancel,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.danger,
              side: const BorderSide(color: AppColors.danger),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              textStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text('Cancel Report'),
          ),
        ),
      ],
    );
  }

  // ───────────────────────── build ─────────────────────────

  @override
  Widget build(BuildContext context) {
    const titles = [
      'Part 1 : Basic Information',
      'Part 2 : Incident Details',
      'Part 3 : Evidence Section',
    ];

    return PopScope(
      // Back button: Part 2/3 go to the previous part instead of leaving.
      canPop: _step == 0 && !_submitting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _step > 0 && !_submitting) setState(() => _step--);
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Column(
          children: [
            IncidentHeader(
              onBack:
                  (_step > 0 || Navigator.of(context).canPop()) && !_submitting
                  ? () => Navigator.of(context).maybePop()
                  : null,
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                child: Column(
                  children: [
                    PartTitle(titles[_step]),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.only(top: 20, bottom: 12),
                        child: switch (_step) {
                          0 => _stepOne(),
                          1 => _stepTwo(),
                          _ => _stepThree(),
                        },
                      ),
                    ),
                    _buttons(),
                    SizedBox(
                      height: MediaQuery.of(context).padding.bottom + 20,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── small private widgets ─────────────────────────

class _EvidenceTile extends StatelessWidget {
  final EvidenceFile file;
  final VoidCallback onRemove;
  const _EvidenceTile({required this.file, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final Widget thumb = switch (file.kind) {
      EvidenceKind.photo => ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.memory(
          file.bytes,
          width: 48,
          height: 48,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) =>
              const Icon(Icons.image_outlined, size: 32, color: AppColors.teal),
        ),
      ),
      EvidenceKind.audio => const Icon(
        Icons.graphic_eq,
        size: 36,
        color: AppColors.teal,
      ),
      EvidenceKind.file => const Icon(
        Icons.insert_drive_file_outlined,
        size: 32,
        color: AppColors.teal,
      ),
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.teal),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          SizedBox(width: 48, height: 48, child: Center(child: thumb)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  file.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  file.sizeLabel,
                  style: const TextStyle(fontSize: 10, color: Colors.black54),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 20),
            tooltip: 'Remove',
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}

class _DiscardDialog extends StatelessWidget {
  const _DiscardDialog();

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 40),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Do you want to cancel\nand discard this\nreport?',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              height: 40,
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context, true),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.teal,
                  side: const BorderSide(color: AppColors.teal),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  textStyle: const TextStyle(fontWeight: FontWeight.w700),
                ),
                child: const Text('Yes'),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 40,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context, false),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.teal,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(40),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  textStyle: const TextStyle(fontWeight: FontWeight.w700),
                ),
                child: const Text('No'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
