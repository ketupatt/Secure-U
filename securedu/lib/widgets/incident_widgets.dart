import 'package:flutter/material.dart';

import '../core/app_colors.dart';

InputDecoration incidentDecoration({String? hint, bool error = false}) {
  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: BorderSide(color: c, width: w),
  );

  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: Colors.black38, fontSize: 12),
    isDense: true,
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    enabledBorder: border(error ? AppColors.danger : AppColors.teal),
    focusedBorder: border(error ? AppColors.danger : AppColors.teal, 1.8),
    errorBorder: border(AppColors.danger),
    focusedErrorBorder: border(AppColors.danger, 1.8),
    errorStyle: const TextStyle(fontSize: 11, color: AppColors.danger),
  );
}

class IncidentHeader extends StatelessWidget {
  /// Not used any more: the phone's back button goes back.
  final VoidCallback? onBack;
  const IncidentHeader({super.key, this.onBack});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        24,
        MediaQuery.of(context).padding.top + 16,
        24,
        28,
      ),
      decoration: const BoxDecoration(
        color: AppColors.teal,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
        boxShadow: [
          BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 3)),
        ],
      ),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 24), // the phone's back button is used
              const SizedBox(height: 10),
              const Text(
                'Incident\nReporting Form',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  height: 1.15,
                ),
              ),
            ],
          ),
          // IIUM logo on the right side of the header.
          Positioned(
            right: 0,
            bottom: 0,
            child: SizedBox(
              width: 110, // logo box: change width and height to resize
              height: 50,
              child: Image.asset(
                'assets/images/iium_logo.png',
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PartTitle extends StatelessWidget {
  final String text;
  const PartTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          text,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        const Divider(height: 1, color: Color(0xFFD9D9D9)),
      ],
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
                Icons.keyboard_arrow_down,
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
                        color: i == value ? AppColors.teal : null,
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
    this.color = Colors.black45,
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
