import 'dart:convert';
import 'dart:io';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'models.dart';
import 'store.dart';

class RoutineFormat {
  static String encode(List<Routine> routines) =>
      const JsonEncoder.withIndent('  ').convert({
        'format': 'gym_log_routines',
        'version': 1,
        'routines': routines.map((r) => r.toJson()).toList(),
      });
  static List<Routine> decode(String text) {
    if (utf8.encode(text).length > 2 * 1024 * 1024) {
      throw const FormatException('El archivo supera 2 MB.');
    }
    final Object? document;
    try {
      document = jsonDecode(text);
    } catch (_) {
      throw const FormatException('El archivo no contiene JSON válido.');
    }
    if (document is! Map ||
        document['format'] != 'gym_log_routines' ||
        document['version'] != 1) {
      throw const FormatException(
        'Formato o versión de rutinas no compatible.',
      );
    }
    final rows = document['routines'];
    if (rows is! List || rows.isEmpty || rows.length > 200) {
      throw const FormatException(
        'El archivo debe contener entre 1 y 200 rutinas.',
      );
    }
    return rows.map((row) {
      if (row is! Map) throw const FormatException('Rutina inválida.');
      final entries = row['exercises'];
      final groups = row['groups'];
      if (entries is! List || entries.isEmpty || entries.length > 100) {
        throw const FormatException(
          'Cada rutina necesita entre 1 y 100 ejercicios.',
        );
      }
      if (groups is! List ||
          groups.isEmpty ||
          groups.length > muscleGroups.length ||
          groups.any((g) => !muscleGroups.contains(g))) {
        throw const FormatException('Grupos musculares inválidos.');
      }
      return Routine(
        id: newId(),
        name: _text(row['name'], 'nombre', 80),
        day: _choice(row['day'], weekDays, 'día'),
        groups: groups.cast<String>().toSet().toList(),
        movement: _choice(row['movement'], movements, 'movimiento'),
        exercises: entries.map((e) {
          if (e is! Map) throw const FormatException('Ejercicio inválido.');
          if (e.containsKey('kg') ||
              e.containsKey('weight') ||
              e.containsKey('peso')) {
            throw const FormatException(
              'Las recomendaciones no incluyen peso.',
            );
          }
          return RoutineExercise(
            name: _text(e['name'], 'ejercicio', 80),
            group: _choice(e['group'], muscleGroups, 'grupo muscular'),
            movement: _choice(e['movement'], movements, 'movimiento'),
            machineHint: _text(
              e['machineHint'] ?? '',
              'máquina',
              80,
              empty: true,
            ),
            icon: _choice(e['icon'] ?? 'pesas', visualIcons, 'icono'),
            sets: _number(e['sets'], 'series'),
            reps: _number(e['reps'], 'repeticiones'),
          );
        }).toList(),
      );
    }).toList();
  }

  static String _text(
    dynamic value,
    String field,
    int max, {
    bool empty = false,
  }) {
    if (value is! String ||
        (!empty && value.trim().isEmpty) ||
        value.length > max) {
      throw FormatException('Campo $field inválido.');
    }
    return value.trim();
  }

  static String _choice(dynamic value, List<String> choices, String field) {
    if (!choices.contains(value)) {
      throw FormatException('Campo $field inválido.');
    }
    return value as String;
  }

  static int _number(dynamic value, String field) {
    if (value is! int || value <= 0 || value > 1000) {
      throw FormatException('Campo $field debe estar entre 1 y 1000.');
    }
    return value;
  }
}

String historyCsv(GymStore store, {String? machineId, String? exerciseId}) {
  final rows = <List<Object>>[
    [
      'fecha',
      'ejercicio',
      'maquina',
      'grupo_muscular',
      'movimiento',
      'peso_kg',
      'repeticiones',
      'ejercicio_id',
      'serie_id',
      'maquina_id',
    ],
  ];
  final entries = <({Exercise exercise, WorkoutSet set})>[];
  for (final e in store.exercises) {
    if (exerciseId != null && e.id != exerciseId) {
      continue;
    }
    for (final s in e.sets) {
      if (machineId != null && s.machineId != machineId) continue;
      entries.add((exercise: e, set: s));
    }
  }
  entries.sort((a, b) => b.set.date.compareTo(a.set.date));
  for (final entry in entries) {
    final e = entry.exercise, s = entry.set;
    rows.add([
      s.date.toIso8601String(),
      e.name,
      store.machine(s.machineId)?.name ??
          (s.machineId == null ? 'Sin máquina' : 'Equipo eliminado'),
      e.group,
      e.movement,
      s.kg ?? '',
      s.reps,
      e.id,
      s.id,
      s.machineId ?? '',
    ]);
  }
  String cell(Object value) {
    var text = value.toString();
    if (value is String && RegExp(r'^\s*[=+@\-]').hasMatch(text)) {
      text = "'$text";
    }
    return '"${text.replaceAll('"', '""')}"';
  }

  return '\uFEFF${rows.map((r) => r.map(cell).join(',')).join('\r\n')}\r\n';
}

Future<bool> saveExport(
  BuildContext context,
  String content,
  String filename,
  String mime,
) async {
  final bytes = utf8.encode(content);
  if (Platform.isAndroid || Platform.isIOS) {
    final box = context.findRenderObject() as RenderBox?;
    final result = await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, mimeType: mime)],
        fileNameOverrides: [filename],
        sharePositionOrigin: box == null
            ? const Rect.fromLTWH(0, 0, 1, 1)
            : box.localToGlobal(Offset.zero) & box.size,
      ),
    );
    return result.status != ShareResultStatus.dismissed;
  }
  final location = await getSaveLocation(suggestedName: filename);
  if (location == null) return false;
  await XFile.fromData(
    bytes,
    mimeType: mime,
    name: filename,
  ).saveTo(location.path);
  return true;
}

Future<List<Routine>?> pickRoutinesFile() async {
  final file = await openFile(
    acceptedTypeGroups: const [
      XTypeGroup(
        label: 'Rutinas JSON',
        extensions: ['json'],
        mimeTypes: ['application/json', 'text/plain'],
        uniformTypeIdentifiers: ['public.json'],
      ),
    ],
  );
  if (file == null) return null;
  if (await file.length() > 2 * 1024 * 1024) {
    throw const FormatException('El archivo supera 2 MB.');
  }
  return RoutineFormat.decode(await file.readAsString());
}

const recommendations = [
  Routine(
    id: 'push',
    name: 'Empujar · Pecho, hombros y tríceps',
    movement: 'Empujar',
    groups: ['Pecho', 'Hombros', 'Tríceps'],
    exercises: [
      RoutineExercise(
        name: 'Press de pecho',
        group: 'Pecho',
        movement: 'Empujar',
        machineHint: 'Máquina de pecho',
        icon: 'pecho',
      ),
      RoutineExercise(
        name: 'Press de hombros',
        group: 'Hombros',
        movement: 'Empujar',
        machineHint: 'Máquina de hombros',
        icon: 'pesas',
      ),
      RoutineExercise(
        name: 'Extensión de tríceps',
        group: 'Tríceps',
        movement: 'Empujar',
        machineHint: 'Polea',
        icon: 'polea',
      ),
    ],
  ),
  Routine(
    id: 'pull',
    name: 'Jalar · Espalda y bíceps',
    movement: 'Jalar',
    groups: ['Espalda', 'Bíceps'],
    exercises: [
      RoutineExercise(
        name: 'Jalón al pecho',
        group: 'Espalda',
        movement: 'Jalar',
        machineHint: 'Polea alta',
        icon: 'espalda',
      ),
      RoutineExercise(
        name: 'Remo sentado',
        group: 'Espalda',
        movement: 'Jalar',
        machineHint: 'Remo',
        icon: 'remo',
      ),
      RoutineExercise(
        name: 'Curl de bíceps',
        group: 'Bíceps',
        movement: 'Jalar',
        machineHint: 'Polea',
        icon: 'brazos',
      ),
    ],
  ),
  Routine(
    id: 'legs',
    name: 'Piernas · Empujar y jalar',
    movement: 'Mixto',
    groups: ['Piernas'],
    exercises: [
      RoutineExercise(
        name: 'Prensa de piernas',
        group: 'Piernas',
        movement: 'Empujar',
        machineHint: 'Prensa',
        icon: 'piernas',
      ),
      RoutineExercise(
        name: 'Curl femoral',
        group: 'Piernas',
        movement: 'Jalar',
        machineHint: 'Máquina femoral',
        icon: 'piernas',
      ),
      RoutineExercise(
        name: 'Extensión de cuádriceps',
        group: 'Piernas',
        movement: 'Empujar',
        machineHint: 'Máquina de cuádriceps',
        icon: 'piernas',
      ),
    ],
  ),
];
