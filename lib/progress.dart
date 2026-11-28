import 'dart:math';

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
  bool showExercise = false;
  DateTime month = DateUtils.dateOnly(DateTime.now());
  DateTime day = DateUtils.dateOnly(DateTime.now());
  String? group;
  String? exerciseId;
  String? machineId;

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final groups = muscleGroups
        .where(
          (g) => store.exercises.any((e) => e.group == g && e.sets.isNotEmpty),
        )
        .toList();
    final selectedGroup = groups.contains(group) ? group : groups.firstOrNull;
    if (selectedGroup == null) {
      return pageBody([
        const EmptyState(
          title: 'Todavía no hay progreso registrado',
          text:
              'Registra una serie para ver la actividad de su grupo muscular.',
        ),
      ]);
    }
    final exercises = store.exercises
        .where((e) => e.group == selectedGroup && e.sets.isNotEmpty)
        .toList();
    final exercise =
        exercises.where((e) => e.id == exerciseId).firstOrNull ??
        exercises.first;
    final teams = exercise.sets.map((s) => s.machineId).toSet();
    final selectedMachine = teams.contains(machineId) ? machineId : teams.first;
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day - now.weekday + 1);
    final weeks = List.generate(
      8,
      (i) => DateTime(monday.year, monday.month, monday.day - i * 7),
    );
    final exerciseSets = exercise.sets.where(
      (s) => s.machineId == selectedMachine,
    );

    return pageBody([
      SegmentedButton<bool>(
        segments: const [
          ButtonSegment(value: false, label: Text('Actividad')),
          ButtonSegment(value: true, label: Text('Ejercicio')),
        ],
        selected: {showExercise},
        onSelectionChanged: (value) =>
            setState(() => showExercise = value.single),
      ),
      gap,
      if (!showExercise)
        ...calendar(context)
      else ...[
        DropdownButtonFormField<String>(
          key: ValueKey(selectedGroup),
          initialValue: selectedGroup,
          decoration: const InputDecoration(labelText: 'Grupo muscular'),
          items: [
            for (final g in groups) DropdownMenuItem(value: g, child: Text(g)),
          ],
          onChanged: (value) => setState(() {
            group = value;
            exerciseId = null;
            machineId = null;
          }),
        ),
        gap,
        DropdownButtonFormField<String>(
          key: ValueKey(exercise.id),
          initialValue: exercise.id,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Ejercicio'),
          items: [
            for (final e in exercises)
              DropdownMenuItem(value: e.id, child: Text(e.name)),
          ],
          onChanged: (value) => setState(() {
            exerciseId = value;
            machineId = null;
          }),
        ),
        if (teams.length > 1) ...[
          gap,
          DropdownButtonFormField<int>(
            key: ValueKey((exercise.id, selectedMachine)),
            isExpanded: true,
            initialValue: teams.toList().indexOf(selectedMachine),
            decoration: const InputDecoration(labelText: 'Equipo'),
            items: [
              for (final (i, id) in teams.indexed)
                DropdownMenuItem(
                  value: i,
                  child: Text(
                    id == null
                        ? 'Sin máquina / peso libre'
                        : store.machine(id)?.name ?? 'Equipo eliminado',
                  ),
                ),
            ],
            onChanged: (index) =>
                setState(() => machineId = teams.elementAt(index!)),
          ),
          gap,
        ] else if (store.machine(selectedMachine) case final machine?)
          Text(machine.name),
        for (final week in weeks)
          _exerciseRow(week, _inWeek(exerciseSets, week)),
      ],
    ]);
  }

  Iterable<WorkoutSet> _inWeek(Iterable<WorkoutSet> sets, DateTime start) {
    final end = DateTime(start.year, start.month, start.day + 7);
    return sets.where((s) => !s.date.isBefore(start) && s.date.isBefore(end));
  }

  List<Widget> calendar(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final labels = MaterialLocalizations.of(context);
    final activity = <DateTime, Map<String, List<WorkoutSet>>>{};
    for (final exercise in widget.store.exercises) {
      for (final set in exercise.sets) {
        final date = DateUtils.dateOnly(set.date.toLocal());
        final groups = activity.putIfAbsent(date, () => {});
        groups.putIfAbsent(exercise.group, () => []).add(set);
      }
    }
    final first = DateTime(month.year, month.month);
    final offset = first.weekday - 1;
    final last = DateUtils.getDaysInMonth(month.year, month.month);
    final selected = activity[day] ?? {};
    final monday = DateTime(day.year, day.month, day.day - day.weekday + 1);
    final weekly = <String, List<WorkoutSet>>{};
    for (var i = 0; i < 7; i++) {
      final date = DateTime(monday.year, monday.month, monday.day + i);
      for (final entry in (activity[date] ?? {}).entries) {
        weekly.putIfAbsent(entry.key, () => []).addAll(entry.value);
      }
    }
    return [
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
                                          MuscleArt(group: trained.first),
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
      for (final entry in selected.entries)
        _muscleSummary(entry.key, entry.value),
      if (weekly.isNotEmpty) ...[
        gap,
        Text(
          'Semana del ${labels.formatShortDate(monday)}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        for (final entry in weekly.entries)
          _muscleSummary(entry.key, entry.value),
      ],
    ];
  }

  void changeMonth(int offset) => setState(() {
    month = DateTime(month.year, month.month + offset);
    day = month;
  });

  Widget _muscleSummary(String group, List<WorkoutSet> sets) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: SizedBox.square(dimension: 42, child: MuscleArt(group: group)),
    title: Text(group),
    subtitle: Text(
      '${sets.length} series · ${sets.fold(0, (sum, set) => sum + set.reps)} rep.',
    ),
  );

  Widget _exerciseRow(DateTime week, Iterable<WorkoutSet> sets) {
    WorkoutSet? heaviest;
    var unloadedReps = 0;
    for (final set in sets) {
      final kg = set.kg;
      if (kg == null) {
        unloadedReps = max(unloadedReps, set.reps);
      } else if (heaviest == null ||
          kg > heaviest.kg! ||
          (kg == heaviest.kg && set.reps > heaviest.reps)) {
        heaviest = set;
      }
    }
    final lines = [
      if (heaviest != null)
        '${loadLabel(heaviest.kg!)} × ${heaviest.reps} rep.',
      if (unloadedReps > 0) 'Sin carga externa · $unloadedReps rep.',
    ];
    return Card(
      child: ListTile(
        leading: const Icon(Icons.calendar_today_outlined),
        title: Text('${week.day}/${week.month}'),
        subtitle: Text(lines.isEmpty ? 'Sin series' : lines.join('\n')),
      ),
    );
  }
}
