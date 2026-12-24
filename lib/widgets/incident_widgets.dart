import 'package:flutter/material.dart';

import '../core/app_colors.dart';

InputDecoration incidentDecoration({String? hint, bool error = false}) {
  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(8),
    borderSide: BorderSide(color: c, width: w),
  );

  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: Colors.black38, fontSize: 12),
    isDense: true,
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    enabledBorder: border(error ? AppColors.danger : AppColors.inputBorder),
    focusedBorder: border(error ? AppColors.danger : AppColors.formTeal, 1.8),
    errorBorder: border(AppColors.danger),
    focusedErrorBorder: border(AppColors.danger, 1.8),
    errorStyle: const TextStyle(fontSize: 11, color: AppColors.danger),
  );
}

/// White card used on the report form and the profile page.
class SectionCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const SectionCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(12),
  });

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: const BorderSide(color: AppColors.cardBorder),
    ),
    child: SizedBox(
      width: double.infinity,
      child: Padding(padding: padding, child: child),
    ),
  );
}

/// Title, IIUM logo, 3-step progress bar and the name of the current part.
class IncidentHeader extends StatelessWidget {
  final int step; // 0, 1, 2
  final String partTitle;
  const IncidentHeader({
    super.key,
    required this.step,
    required this.partTitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.of(context).padding.top + 12,
        16,
        12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => Navigator.maybePop(context),
                icon: const Icon(Icons.arrow_back_rounded),
                color: AppColors.ink,
                padding: EdgeInsets.zero,
                alignment: Alignment.centerLeft,
                tooltip: 'Back',
              ),
              const Expanded(
                child: Text(
                  'Incident\nReporting Form',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                  ),
                ),
              ),
              SizedBox(
                width: 80,
                height: 40,
                child: Image.asset(
                  'assets/images/iium_logo.png',
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: Container(
                    height: 3,
                    color: i <= step
                        ? AppColors.formTeal
                        : const Color(0xFFE2E4E6),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Text(
            partTitle,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class FieldLabel extends StatelessWidget {
  final String text;
  const FieldLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// One dropdown used for Category, Location, Month, Day, Year and AM/PM.
class IncidentDropdown<T> extends StatelessWidget {
  final String hint;
  final T? value;
  final List<T> items;
  final String Function(T) labelOf;
  final ValueChanged<T?> onChanged;
  final bool error; // red border only
  final String? errorText; // red border + message

  const IncidentDropdown({
    super.key,
    required this.hint,
    required this.value,
    required this.items,
    required this.labelOf,
    required this.onChanged,
    this.error = false,
    this.errorText,
  });

  @override
  Widget build(BuildContext context) {
    final hasError = error || errorText != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InputDecorator(
          decoration: incidentDecoration(error: hasError),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              value: value,
              isExpanded: true,
              isDense: true,
              itemHeight: null, // long names may wrap to 2 lines
              menuMaxHeight: 320,
              dropdownColor: Colors.white,
              borderRadius: BorderRadius.circular(12),
              icon: const Icon(
                Icons.arrow_drop_down,
                size: 18,
                color: Colors.black87,
              ),
              hint: Text(
                hint,
                style: const TextStyle(color: Colors.black38, fontSize: 12),
              ),
              style: const TextStyle(color: Colors.black, fontSize: 12),
              onChanged: onChanged,
              selectedItemBuilder: (_) => [
                for (final i in items)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      labelOf(i),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              items: [
                for (final i in items)
                  DropdownMenuItem<T>(
                    value: i,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: i == value ? AppColors.formTeal : null,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        labelOf(i),
                        style: TextStyle(
                          fontSize: 12,
                          color: i == value ? Colors.white : Colors.black,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (errorText != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text(
              errorText!,
              style: const TextStyle(fontSize: 11, color: AppColors.danger),
            ),
          ),
      ],
    );
  }
}

/// Dotted rounded border for the evidence upload box.
class DashedBorder extends StatelessWidget {
  final Widget child;
  final double radius;
  final Color color;

  const DashedBorder({
    super.key,
    required this.child,
    this.radius = 12,
    this.color = AppColors.inputBorder,
  });

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _DashedPainter(color, radius), child: child);
}

class _DashedPainter extends CustomPainter {
  final Color color;
  final double radius;
  _DashedPainter(this.color, this.radius);

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + 4), paint);
        d += 7;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedPainter old) =>
      old.color != color || old.radius != radius;
}
