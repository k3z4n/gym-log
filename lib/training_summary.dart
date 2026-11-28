import 'package:material_ui/material_ui.dart';

import 'models.dart';
import 'muscle_art.dart';

class TrainingSummary extends StatelessWidget {
  const TrainingSummary({super.key, required this.exercises});

  final List<Exercise> exercises;

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(DateTime.now());
    final start = DateTime(today.year, today.month, today.day - 6);
    final days = <DateTime>{};
    final lastTrained = <String, DateTime>{};
    for (final exercise in exercises) {
      for (final set in exercise.sets) {
        final day = DateUtils.dateOnly(set.date.toLocal());
        if (day.isAfter(today)) continue;
        if (!day.isBefore(start)) days.add(day);
        final previous = lastTrained[exercise.group];
        if (exercise.group != 'Otro' &&
            (previous == null || day.isAfter(previous))) {
          lastTrained[exercise.group] = day;
        }
      }
    }

    String? focus;
    for (final group in muscleGroups) {
      final last = lastTrained[group];
      if (last == null || last == today) continue;
      if (focus == null || last.isBefore(lastTrained[focus]!)) focus = group;
    }

    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.surfaceContainerHigh,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${days.length} de 7 días con entrenamiento',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    focus != null
                        ? 'Si entrenas hoy, podrías enfocarte en $focus. Es el grupo que hace más tiempo no trabajas.'
                        : lastTrained.isEmpty
                        ? 'Registra tus series para recibir ideas de enfoque.'
                        : 'Para tu próxima sesión, elige el grupo que prefieras trabajar.',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (focus != null) ...[
              const SizedBox(width: 12),
              SizedBox.square(dimension: 44, child: MuscleArt(group: focus)),
            ],
          ],
        ),
      ),
    );
  }
}
