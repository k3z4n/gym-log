import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'common.dart';
import 'models.dart';
import 'store.dart';

class ProgressPage extends StatefulWidget {
  const ProgressPage({super.key, required this.store});
  final GymStore store;

  @override
  State<ProgressPage> createState() => _ProgressPageState();
}

class _ProgressPageState extends State<ProgressPage> {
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
    final groupSets = exercises.expand((e) => e.sets);
    final exerciseSets = exercise.sets.where(
      (s) => s.machineId == selectedMachine,
    );

    return pageBody([
      const Text(
        'Progreso',
        style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
      ),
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
      const Text('Actividad semanal'),
      for (final week in weeks) _activityRow(week, _inWeek(groupSets, week)),
      gap,
      DropdownButtonFormField<String>(
        key: ValueKey(exercise.id),
        initialValue: exercise.id,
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
      DropdownButtonFormField<int>(
        key: ValueKey((exercise.id, selectedMachine)),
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
      const Text('Evolución semanal del ejercicio'),
      for (final week in weeks) _exerciseRow(week, _inWeek(exerciseSets, week)),
    ]);
  }

  Iterable<WorkoutSet> _inWeek(Iterable<WorkoutSet> sets, DateTime start) {
    final end = DateTime(start.year, start.month, start.day + 7);
    return sets.where((s) => !s.date.isBefore(start) && s.date.isBefore(end));
  }

  Widget _activityRow(DateTime week, Iterable<WorkoutSet> sets) => _row(
    week,
    sets.isEmpty
        ? '—'
        : '${sets.length} series · ${sets.fold(0, (sum, s) => sum + s.reps)} repeticiones',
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
    return _row(week, lines.isEmpty ? '—' : lines.join('\n'));
  }

  Widget _row(DateTime week, String detail) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text('Semana del ${week.day}/${week.month}/${week.year}'),
    subtitle: Text(detail),
  );
}
