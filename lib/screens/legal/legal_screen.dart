import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../core/legal_text.dart';

/// English / Bahasa Melayu switch. Used here and in the consent pop-up.
class LanguageToggle extends StatelessWidget {
  const LanguageToggle({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: legalMalay,
      builder: (_, ms, _) => SizedBox(
        width: double.infinity,
        child: SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: false, label: Text('English')),
            ButtonSegment(value: true, label: Text('Bahasa Melayu')),
          ],
          selected: {ms},
          onSelectionChanged: (s) => legalMalay.value = s.first,
          style: ButtonStyle(
            side: const WidgetStatePropertyAll(
              BorderSide(color: AppColors.teal),
            ),
            backgroundColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected)
                  ? AppColors.teal
                  : Colors.white,
            ),
            foregroundColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected)
                  ? Colors.white
                  : AppColors.teal,
            ),
          ),
        ),
      ),
    );
  }
}

/// Privacy Policy, Terms of Service or About, in either language.
class LegalScreen extends StatefulWidget {
  final LegalType type;
  const LegalScreen(this.type, {super.key});

  static Future<void> open(BuildContext context, LegalType type) {
    return Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => LegalScreen(type)),
    );
  }

  @override
  State<LegalScreen> createState() => _LegalScreenState();
}

class _LegalScreenState extends State<LegalScreen> {
  // Same colours as Profile & Settings.
  static const _green = Color(0xFF35736E);
  static const _tint = Color(0xFFE5F1F1);
  static const _line = Color(0xFFEAEAEA);
  static const _page = Color(0xFFF5F5F5);
  static const _body = Color(0xFF3F4A48);

  /// Sections currently open. The first one starts open.
  final Set<int> _open = {0};

  // One icon per section, in the same order as the text in legal_text.dart.
  List<IconData> get _icons => switch (widget.type) {
    LegalType.privacy => const [
      Icons.folder_outlined,
      Icons.lightbulb_outline,
      Icons.checklist_rounded,
      Icons.location_on_outlined,
      Icons.phone_android_outlined,
      Icons.visibility_outlined,
      Icons.lock_outline,
      Icons.schedule_outlined,
      Icons.verified_user_outlined,
      Icons.forum_outlined,
    ],
    LegalType.terms => const [
      Icons.groups_outlined,
      Icons.emergency_outlined,
      Icons.person_outline,
      Icons.edit_note_rounded,
      Icons.attach_file_rounded,
      Icons.confirmation_number_outlined,
      Icons.sos_rounded,
      Icons.gavel_outlined,
      Icons.info_outline,
      Icons.update_rounded,
    ],
    LegalType.about => const [
      Icons.touch_app_outlined,
      Icons.groups_outlined,
      Icons.lock_outline,
      Icons.tag_rounded,
      Icons.mail_outline,
    ],
  };

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: legalMalay,
      builder: (context, ms, _) {
        final doc = LegalText.doc(widget.type, ms);
        // The About page is short, so it is always fully open.
        final collapsible = doc.numbered;
        final allOpen = _open.length == doc.sections.length;

        return Scaffold(
          backgroundColor: _page,
          appBar: AppBar(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            titleSpacing: 0,
            title: Text(
              doc.title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 14, 12, 24),
                  children: [
                    const LanguageToggle(),
                    const SizedBox(height: 12),
                    _introCard(doc),
                    if (collapsible)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () => setState(() {
                            if (allOpen) {
                              _open.clear();
                            } else {
                              _open.addAll(
                                List.generate(doc.sections.length, (i) => i),
                              );
                            }
                          }),
                          style: TextButton.styleFrom(foregroundColor: _green),
                          icon: Icon(
                            allOpen
                                ? Icons.unfold_less_rounded
                                : Icons.unfold_more_rounded,
                            size: 18,
                          ),
                          label: Text(
                            allOpen
                                ? (ms ? 'Tutup semua' : 'Collapse all')
                                : (ms ? 'Buka semua' : 'Expand all'),
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      )
                    else
                      const SizedBox(height: 10),
                    for (var i = 0; i < doc.sections.length; i++)
                      _sectionCard(doc, i, collapsible),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _introCard(LegalDoc doc) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _tint,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            doc.title,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: _green,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            doc.intro,
            style: const TextStyle(fontSize: 13.5, height: 1.55, color: _body),
          ),
          if (doc.numbered) ...[
            const SizedBox(height: 10),
            Text(
              LegalText.updated,
              style: const TextStyle(fontSize: 11, color: AppColors.mutedText),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sectionCard(LegalDoc doc, int i, bool collapsible) {
    final section = doc.sections[i];
    final open = !collapsible || _open.contains(i);
    final icons = _icons;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: _line),
        ),
        child: Column(
          children: [
            Semantics(
              header: true,
              button: collapsible,
              expanded: collapsible ? open : null,
              child: InkWell(
                onTap: collapsible
                    ? () => setState(
                        () =>
                            _open.contains(i) ? _open.remove(i) : _open.add(i),
                      )
                    : null,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 17,
                        backgroundColor: _tint,
                        child: Icon(
                          i < icons.length ? icons[i] : Icons.article_outlined,
                          size: 18,
                          color: _green,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          doc.numbered
                              ? '${i + 1}. ${section.title}'
                              : section.title,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (collapsible)
                        AnimatedRotation(
                          turns: open ? 0.5 : 0,
                          duration: const Duration(milliseconds: 180),
                          child: const Icon(
                            Icons.expand_more_rounded,
                            color: _green,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 180),
              alignment: Alignment.topCenter,
              child: open
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                      child: _sectionBody(section.body),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }

  /// Turns "• " lines into spaced bullets with a bold lead-in before ":".
  Widget _sectionBody(String body) {
    const style = TextStyle(fontSize: 13.5, height: 1.6, color: _body);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 1, color: _line),
        const SizedBox(height: 4),
        for (final line in body.split('\n'))
          if (line.startsWith('• '))
            _bullet(line.substring(2), style)
          else
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(line, style: style),
            ),
      ],
    );
  }

  Widget _bullet(String text, TextStyle style) {
    final colon = text.indexOf(': ');
    final hasLead = colon > 0 && colon < 60;

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 8, right: 10),
            child: CircleAvatar(radius: 3, backgroundColor: _green),
          ),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  if (hasLead)
                    TextSpan(
                      text: text.substring(0, colon + 1),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Colors.black87,
                      ),
                    ),
                  TextSpan(text: hasLead ? text.substring(colon + 1) : text),
                ],
              ),
              style: style,
            ),
          ),
        ],
      ),
    );
  }
}
