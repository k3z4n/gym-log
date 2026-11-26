import 'dart:math';
import 'dart:typed_data';

const muscleGroups = [
  'Piernas',
  'Pecho',
  'Espalda',
  'Hombros',
  'Bíceps',
  'Tríceps',
  'Brazos',
  'Abdomen',
  'Otro',
];
const movements = ['Empujar', 'Jalar', 'Mixto'];
const weekDays = [
  'Sin día fijo',
  'Lunes',
  'Martes',
  'Miércoles',
  'Jueves',
  'Viernes',
  'Sábado',
  'Domingo',
];
const visualIcons = [
  'pesas',
  'polea',
  'piernas',
  'pecho',
  'espalda',
  'brazos',
  'cuerpo',
  'remo',
];

class WorkoutSet {
  const WorkoutSet({
    required this.id,
    required this.kg,
    required this.reps,
    required this.date,
    this.unit = LoadUnit.kg,
    this.machineId,
  });
  final String id;
  final double? kg;
  final LoadUnit unit;
  final String? machineId;
  final int reps;
  final DateTime date;
}

class Machine {
  const Machine({
    required this.id,
    required this.name,
    this.photo,
    this.icon = 'pesas',
    this.visuals = const [],
  });
  final String id, name, icon;
  final Uint8List? photo;
  final List<Visual> visuals;
}

class Visual {
  const Visual({this.photo, this.icon = 'pesas'});
  final Uint8List? photo;
  final String icon;
}

class Exercise {
  const Exercise({
    required this.id,
    required this.name,
    required this.group,
    this.movement = 'Mixto',
    this.machineId,
    this.photo,
    this.icon = 'pesas',
    this.sets = const [],
  });
  final String id, name, group, movement, icon;
  final String? machineId;
  final Uint8List? photo;
  final List<WorkoutSet> sets;
  double? get record => loadRecord(sets);

  WorkoutSet? startingSet(int? reps) {
    if (reps == null || reps <= 0) return null;
    for (final set in sets) {
      if (set.machineId == machineId && (set.kg ?? 0) > 0 && set.reps >= reps) {
        return set;
      }
    }
    return null;
  }
}

class RoutineExercise {
  const RoutineExercise({
    required this.name,
    required this.group,
    this.movement = 'Mixto',
    this.machineHint = '',
    this.icon = 'pesas',
    this.sets = 3,
    this.reps = 10,
  });
  final String name, group, movement, machineHint, icon;
  final int sets, reps;
  Map<String, Object> toJson() => {
    'name': name,
    'group': group,
    'movement': movement,
    'machineHint': machineHint,
    'icon': icon,
    'sets': sets,
    'reps': reps,
  };
}

class Routine {
  const Routine({
    required this.id,
    required this.name,
    this.day = 'Sin día fijo',
    this.groups = const [],
    this.movement = 'Mixto',
    required this.exercises,
  });
  final String id, name, day, movement;
  final List<String> groups;
  final List<RoutineExercise> exercises;
  Map<String, Object> toJson() => {
    'name': name,
    'day': day,
    'groups': groups,
    'movement': movement,
    'exercises': exercises.map((e) => e.toJson()).toList(),
  };
}

enum LoadUnit {
  kg,
  lb;

  static const kgPerLb = 0.45359237;
  double fromKg(double kg) => this == lb ? kg / kgPerLb : kg;
  double toKg(double value) => this == lb ? value * kgPerLb : value;
}

String loadLabel(double kg) =>
    '${weight(kg)} kg / ${weight(LoadUnit.lb.fromKg(kg))} lb';

double? loadRecord(Iterable<WorkoutSet> sets) {
  final loads = sets.map((s) => s.kg).whereType<double>().where((kg) => kg > 0);
  return loads.isEmpty ? null : loads.reduce(max);
}

String weight(double kg) => kg == kg.roundToDouble()
    ? kg.toInt().toString()
    : kg
          .toStringAsFixed(3)
          .replaceFirst(RegExp(r'0+$'), '')
          .replaceFirst(RegExp(r'\.$'), '');
String newId() => List.generate(
  16,
  (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
).join();
String dateLabel(DateTime date) =>
    '${date.day}/${date.month}/${date.year} · ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
