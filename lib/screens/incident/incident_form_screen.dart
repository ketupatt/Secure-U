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
  final _date = TextEditingController();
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
  DateTime? _pickedDate;
  TimeOfDay? _pickedTime;
  String? _timeError;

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
    _date.dispose();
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

  DateTime? _incidentAt() {
    final d = _pickedDate;
    final t = _pickedTime;
    if (d == null || t == null) return null;
    return DateTime(d.year, d.month, d.day, t.hour, t.minute);
  }

  Future<void> _selectDate() async {
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _pickedDate ?? now,
      firstDate: DateTime(2020),
      lastDate: now,
    );
    if (d == null || !mounted) return;
    setState(() {
      _pickedDate = d;
      _date.text = '${d.day} ${IncidentOptions.monthLabel(d.month)} ${d.year}';
      _timeError = null;
    });
  }

  Future<void> _selectTime() async {
    FocusScope.of(context).unfocus();
    final t = await showTimePicker(
      context: context,
      initialTime: _pickedTime ?? TimeOfDay.now(),
    );
    if (t == null || !mounted) return;
    setState(() {
      _pickedTime = t;
      _time.text = t.format(context);
      _timeError = null;
    });
  }

  void _nextFromStep2() {
    FocusScope.of(context).unfocus();
    final fieldsOk = _form2.currentState!.validate();
    final at = _incidentAt();
    setState(() {
      _timeError = at != null && at.isAfter(DateTime.now())
          ? 'The incident date/time cannot be in the future'
          : null;
    });
    if (!fieldsOk || _timeError != null) return;
    setState(() => _step = 2);
  }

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
        _ => FileType.custom,
      };

      // File Picker 13 API
      final files = await FilePicker.pickFiles(
        type: type,
        allowedExtensions: type == FileType.custom ? _fileExtensions : null,
      );

      // Empty list means the user cancelled.
      if (files.isEmpty) return;

      for (final file in files) {
        final bytes = await file.readAsBytes();

        _addFile(EvidenceFile(name: file.name, bytes: bytes, kind: kind));

        if (!mounted) return;
      }
    } catch (e) {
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

  Widget _categoryList() {
    const options = IncidentOptions.categories;
    return Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(
          color: _categoryError == null
              ? AppColors.inputBorder
              : AppColors.danger,
        ),
      ),
      child: Column(
        children: [
          for (final (i, o) in options.indexed) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.cardBorder),
            Semantics(
              inMutuallyExclusiveGroup: true,
              checked: _categoryCode == o.code,
              child: InkWell(
                onTap: () => setState(() {
                  _categoryCode = o.code;
                  _categoryError = null;
                }),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _categoryCode == o.code
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        size: 18,
                        color: _categoryCode == o.code
                            ? AppColors.formTeal
                            : AppColors.mutedText,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          o.label,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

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
          _categoryList(),
          if (_categoryError != null)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Text(
                _categoryError!,
                style: const TextStyle(fontSize: 11, color: AppColors.danger),
              ),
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
          TextFormField(
            controller: _date,
            readOnly: true,
            onTap: _selectDate,
            style: const TextStyle(fontSize: 12),
            decoration: incidentDecoration(hint: 'Select Date'),
            validator: (_) =>
                _pickedDate == null ? 'Please select the incident date' : null,
          ),
          const SizedBox(height: 18),
          const FieldLabel('Time'),
          TextFormField(
            controller: _time,
            readOnly: true,
            onTap: _selectTime,
            style: const TextStyle(fontSize: 12),
            decoration: incidentDecoration(
              hint: 'Select Time',
              error: _timeError != null,
            ),
            validator: (_) =>
                _pickedTime == null ? 'Please select the incident time' : null,
          ),
          if (_timeError != null)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Text(
                _timeError!,
                style: const TextStyle(fontSize: 11, color: AppColors.danger),
              ),
            ),
        ],
      ),
    );
  }

  // ───────────────────────── Part 3 UI ─────────────────────────

  Widget _stepThree() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        ConstrainedBox(
          // Stops the box stretching too wide on web or tablet.
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x12000000),
                      blurRadius: 18,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: PopupMenuButton<_Source>(
                  tooltip: '',
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  onSelected: _pick,
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: _Source.library,
                      child: Text('Photo Library'),
                    ),
                    PopupMenuItem(
                      value: _Source.file,
                      child: Text('Upload File'),
                    ),
                    PopupMenuItem(
                      value: _Source.audio,
                      child: Text('Upload Audio'),
                    ),
                    PopupMenuItem(
                      value: _Source.camera,
                      child: Text('Take a Picture'),
                    ),
                  ],
                  child: DashedBorder(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 32,
                      ),
                      child: SizedBox(
                        width: double.infinity,
                        child: Column(
                          children: [
                            CircleAvatar(
                              radius: 32,
                              backgroundColor: AppColors.formTeal.withValues(
                                alpha: 0.10,
                              ),
                              child: const Icon(
                                Icons.cloud_upload_outlined,
                                size: 32,
                                color: AppColors.formTeal,
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              'Tap to upload evidence',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Photo, audio, video or PDF (max. 30 MB each)',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.black54,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Evidence is optional. You can attach up to 5 files.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: Colors.black54),
              ),
              if (_evidence.isNotEmpty) const SizedBox(height: 16),
              for (var i = 0; i < _evidence.length; i++)
                _EvidenceTile(
                  file: _evidence[i],
                  onRemove: () => setState(() => _evidence.removeAt(i)),
                ),
            ],
          ),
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
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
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
        AppColors.formTeal,
        _step == 0 ? _nextFromStep1 : _nextFromStep2,
      );
    }
    return Column(
      children: [
        _filledButton(
          'Submit',
          AppColors.formTeal,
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
              backgroundColor: Colors.white,
              foregroundColor: AppColors.danger,
              side: const BorderSide(color: AppColors.danger),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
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
        backgroundColor: AppColors.pageGrey,
        body: Column(
          children: [
            IncidentHeader(step: _step, partTitle: titles[_step]),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                  // A new key starts each part at the top.
                  key: ValueKey(_step),
                  padding: const EdgeInsets.all(12),
                  child: switch (_step) {
                    0 => SectionCard(child: _stepOne()),
                    1 => SectionCard(child: _stepTwo()),
                    _ => ConstrainedBox(
                      // Fill the free space so the upload box sits in the middle.
                      constraints: BoxConstraints(
                        minHeight: box.maxHeight - 24,
                      ),
                      child: _stepThree(),
                    ),
                  },
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                12,
                0,
                12,
                MediaQuery.of(context).padding.bottom + 12,
              ),
              child: _buttons(),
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
          errorBuilder: (_, _, _) => const Icon(
            Icons.image_outlined,
            size: 32,
            color: AppColors.formTeal,
          ),
        ),
      ),
      EvidenceKind.audio => const Icon(
        Icons.graphic_eq,
        size: 36,
        color: AppColors.formTeal,
      ),
      EvidenceKind.file => const Icon(
        Icons.insert_drive_file_outlined,
        size: 32,
        color: AppColors.formTeal,
      ),
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.formTeal),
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
                  foregroundColor: AppColors.formTeal,
                  side: const BorderSide(color: AppColors.formTeal),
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
                  backgroundColor: AppColors.formTeal,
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
