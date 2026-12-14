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
class LegalScreen extends StatelessWidget {
  final LegalType type;
  const LegalScreen(this.type, {super.key});

  static Future<void> open(BuildContext context, LegalType type) {
    return Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => LegalScreen(type)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: legalMalay,
      builder: (context, ms, _) {
        final doc = LegalText.doc(type, ms);
        return Scaffold(
          appBar: AppBar(title: Text(doc.title)),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                  children: [
                    const LanguageToggle(),
                    const SizedBox(height: 18),
                    Text(
                      doc.intro,
                      textAlign: TextAlign.justify,
                      style: const TextStyle(fontSize: 14, height: 1.5),
                    ),
                    if (doc.numbered) ...[
                      const SizedBox(height: 6),
                      Text(
                        LegalText.updated,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.mutedText,
                        ),
                      ),
                    ],
                    for (var i = 0; i < doc.sections.length; i++) ...[
                      const SizedBox(height: 20),
                      Text(
                        doc.numbered
                            ? '${i + 1}. ${doc.sections[i].title}'
                            : doc.sections[i].title,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.teal,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        doc.sections[i].body,
                        textAlign: TextAlign.justify,
                        style: const TextStyle(fontSize: 14, height: 1.5),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
