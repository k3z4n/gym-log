import 'package:material_ui/material_ui.dart';

class MuscleArt extends StatelessWidget {
  const MuscleArt({super.key, required this.group});
  final String group;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _BodyPainter(group, Theme.of(context).colorScheme.primary),
    child: const SizedBox.expand(),
  );
}

class _BodyPainter extends CustomPainter {
  const _BodyPainter(this.group, this.accent);
  final String group;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / 40;
    canvas.translate(
      (size.width - 40 * scale) / 2,
      (size.height - 40 * scale) / 2,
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
      final arms = group == 'Brazos' || group == 'Bíceps' || group == 'Tríceps';
      limb(20 + side * 3, 23, 20 + side * 5, 30, 5, legs);
      limb(20 + side * 5, 30, 20 + side * 6, 37, 4, legs);
      limb(20 + side * 7, 12, 20 + side * 10, 18, 4.5, arms);
      limb(20 + side * 10, 18, 20 + side * 12, 24, 3.5, arms);
      if (group == 'Hombros') {
        limb(20 + side * 6, 12, 20 + side * 8, 13, 5, true);
      }
      if (group == 'Pecho') limb(20 + side * 2, 14, 20 + side * 4, 14, 4, true);
    }
    if (group == 'Abdomen') limb(20, 17, 20, 21, 5, true);
  }

  @override
  bool shouldRepaint(_BodyPainter oldDelegate) =>
      oldDelegate.group != group || oldDelegate.accent != accent;
}
