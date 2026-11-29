import 'package:material_ui/material_ui.dart';

class MuscleArt extends StatelessWidget {
  const MuscleArt({super.key, required this.group, this.focused = false});
  final String group;
  final bool focused;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _BodyPainter(
      group,
      Theme.of(context).colorScheme.primary,
      focused,
    ),
    child: const SizedBox.expand(),
  );
}

class _BodyPainter extends CustomPainter {
  const _BodyPainter(this.group, this.accent, this.focused);
  final String group;
  final Color accent;
  final bool focused;

  @override
  void paint(Canvas canvas, Size size) {
    final (center, span) = !focused
        ? (const Offset(20, 20), 40.0)
        : switch (group) {
            'Piernas' => (const Offset(20, 30), 20.0),
            'Pecho' || 'Espalda' => (const Offset(20, 15), 18.0),
            'Abdomen' => (const Offset(20, 19), 15.0),
            'Hombros' => (const Offset(20, 12), 24.0),
            'Bíceps' || 'Tríceps' || 'Brazos' => (const Offset(29, 18), 18.0),
            _ => (const Offset(20, 20), 40.0),
          };
    final scale = size.shortestSide / span;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(
      size.width / 2 - center.dx * scale,
      size.height / 2 - center.dy * scale,
    );
    canvas.scale(scale);
    final paint = Paint()..strokeCap = StrokeCap.round;
    const base = Color(0xFF77847D);
    void limb(
      double x,
      double y,
      double endX,
      double endY,
      double width,
      bool active,
    ) {
      paint
        ..color = active ? accent : base
        ..strokeWidth = width;
      canvas.drawLine(Offset(x, y), Offset(endX, endY), paint);
    }

    paint.color = base;
    canvas.drawCircle(const Offset(20, 5), 3.5, paint);
    limb(20, 12, 20, 22, 10, group == 'Espalda' || group == 'Otro');
    for (final side in [-1, 1]) {
      final legs = group == 'Piernas';
      final arms =
          group == 'Brazos' ||
          (!focused && (group == 'Bíceps' || group == 'Tríceps'));
      limb(20 + side * 3, 23, 20 + side * 5, 30, 5, legs);
      limb(20 + side * 5, 30, 20 + side * 6, 37, 4, legs);
      limb(20 + side * 7, 12, 20 + side * 10, 18, 4.5, arms);
      limb(20 + side * 10, 18, 20 + side * 12, 24, 3.5, arms);
      if (group == 'Hombros') {
        limb(20 + side * 6, 12, 20 + side * 8, 13, 5, true);
      }
      if (group == 'Pecho') limb(20 + side * 2, 14, 20 + side * 4, 14, 4, true);
    }
    if (focused && group == 'Bíceps') limb(28, 14, 29, 17, 4.5, true);
    if (focused && group == 'Tríceps') limb(30, 13, 31, 16, 4.5, true);
    if (group == 'Abdomen') limb(20, 17, 20, 21, 5, true);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BodyPainter oldDelegate) =>
      oldDelegate.group != group ||
      oldDelegate.accent != accent ||
      oldDelegate.focused != focused;
}
