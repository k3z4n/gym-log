import 'package:material_ui/material_ui.dart';

import 'common.dart';
import 'models.dart';
import 'muscle_art.dart';
import 'store.dart';

class ProgressPage extends StatefulWidget {
  const ProgressPage({super.key, required this.store});
  final GymStore store;

  @override
  State<ProgressPage> createState() => _ProgressPageState();
}

class _ProgressPageState extends State<ProgressPage> {
  DateTime month = DateUtils.dateOnly(DateTime.now());
  DateTime day = DateUtils.dateOnly(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final labels = MaterialLocalizations.of(context);
    final activity =
        <
          DateTime,
          Map<String, Map<Exercise, ({int count, WorkoutSet best})>>
        >{};
    for (final exercise in widget.store.exercises) {
      for (final set in exercise.sets) {
        final date = DateUtils.dateOnly(set.date.toLocal());
        final groups = activity.putIfAbsent(date, () => {});
        final exercises = groups.putIfAbsent(exercise.group, () => {});
        final previous = exercises[exercise];
        exercises[exercise] = (
          count: (previous?.count ?? 0) + 1,
          best: previous == null || _isBetter(set, previous.best)
              ? set
              : previous.best,
        );
      }
    }
    final first = DateTime(month.year, month.month);
    final offset = first.weekday - 1;
    final last = DateUtils.getDaysInMonth(month.year, month.month);
    final selected = activity[day] ?? {};
    return pageBody([
      Row(
        children: [
          IconButton(
            tooltip: 'Mes anterior',
            icon: const Icon(Icons.chevron_left),
            onPressed: () => changeMonth(-1),
          ),
          Expanded(
            child: Text(
              labels.formatMonthYear(first),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          IconButton(
            tooltip: 'Mes siguiente',
            icon: const Icon(Icons.chevron_right),
            onPressed: () => changeMonth(1),
          ),
        ],
      ),
      Row(
        children: [
          for (final name in ['L', 'M', 'X', 'J', 'V', 'S', 'D'])
            Expanded(
              child: Center(
                child: Text(
                  name,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
            ),
        ],
      ),
      for (var row = 0; row * 7 < offset + last; row++)
        Row(
          children: [
            for (var column = 0; column < 7; column++)
              Expanded(
                child: Builder(
                  builder: (context) {
                    final number = row * 7 + column - offset + 1;
                    if (number < 1 || number > last) return const SizedBox();
                    final date = DateTime(first.year, first.month, number);
                    final trained = (activity[date] ?? {}).keys.toList();
                    return Semantics(
                      label: [
                        labels.formatFullDate(date),
                        ...trained,
                      ].join(', '),
                      selected: day == date,
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: Material(
                          color: day == date
                              ? colors.secondaryContainer
                              : trained.isEmpty
                              ? Colors.transparent
                              : colors.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(8),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => setState(() => day = date),
                            child: SizedBox(
                              height: 58,
                              child: Column(
                                children: [
                                  Text(
                                    '$number',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.labelMedium,
                                  ),
                                  if (trained.isNotEmpty)
                                    Expanded(
                                      child: Stack(
                                        alignment: Alignment.center,
                                        children: [
                                          MuscleArt(
                                            group: trained.first,
                                            focused: true,
                                          ),
                                          if (trained.length > 1)
                                            Positioned(
                                              right: 0,
                                              bottom: 0,
                                              child: Text(
                                                '+${trained.length - 1}',
                                                style: Theme.of(
                                                  context,
                                                ).textTheme.labelSmall,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      gap,
      Text(
        labels.formatFullDate(day),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      if (selected.isEmpty) const Text('Sin series registradas.'),
      for (final entry in selected.entries) ...[
        gap,
        Row(
          children: [
            SizedBox.square(
              dimension: 34,
              child: MuscleArt(group: entry.key, focused: true),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                entry.key,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ],
        ),
        for (final item in entry.value.entries)
          ListTile(
            dense: true,
            title: Text(
              "${item.key.name} · ${item.value.count} ${item.value.count == 1 ? 'serie' : 'series'}",
            ),
            subtitle: Text('Mejor serie · ${_setLabel(item.value.best)}'),
          ),
      ],
    ]);
  }

  void changeMonth(int offset) => setState(() {
    month = DateTime(month.year, month.month + offset);
    day = month;
  });

  bool _isBetter(WorkoutSet candidate, WorkoutSet previous) {
    final load = candidate.kg ?? 0;
    final previousLoad = previous.kg ?? 0;
    return load > previousLoad ||
        (load == previousLoad && candidate.reps > previous.reps);
  }

  String _setLabel(WorkoutSet set) {
    final kg = set.kg;
    if (kg == null) return '${set.reps} rep. · Sin carga externa';
    final unit = set.unit;
    return '${weight(unit.fromKg(kg))} ${unit.name} × ${set.reps}';
  }
}
