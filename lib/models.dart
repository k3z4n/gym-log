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
  });
  final String id;
  final double kg;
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
  double? get record => sets.isEmpty ? null : sets.map((s) => s.kg).reduce(max);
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

String weight(double kg) =>
    kg == kg.roundToDouble() ? kg.toInt().toString() : kg.toString();
String newId() => List.generate(
  16,
  (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
).join();
String dateLabel(DateTime date) =>
    '${date.day}/${date.month}/${date.year} · ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
