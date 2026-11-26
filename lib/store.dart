import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' as ffi;
import 'models.dart';

class GymStore extends ChangeNotifier {
  GymStore(this.db);
  final Database db;
  List<Machine> machines = [];
  List<Exercise> exercises = [];
  List<Routine> routines = [];
  static const exerciseSchema =
      'CREATE TABLE exercises (id TEXT PRIMARY KEY, name TEXT NOT NULL, muscle_group TEXT NOT NULL, movement TEXT NOT NULL, machine_id TEXT REFERENCES machines(id) ON DELETE SET NULL, photo BLOB, icon TEXT NOT NULL)';
  static const legacySetSchema =
      '(id TEXT PRIMARY KEY, exercise_id TEXT NOT NULL REFERENCES exercises(id) ON DELETE CASCADE, kg REAL NOT NULL CHECK(kg >= 0), reps INTEGER NOT NULL CHECK(reps > 0), date TEXT NOT NULL)';
  static final setSchema = legacySetSchema.replaceFirst(
    'kg REAL NOT NULL CHECK(kg >= 0)',
    "kg REAL CHECK(kg >= 0), unit TEXT NOT NULL DEFAULT 'kg', machine_id TEXT",
  );
  static const planSchema =
      '(routine_id TEXT NOT NULL REFERENCES routines(id) ON DELETE CASCADE, position INTEGER NOT NULL, name TEXT NOT NULL, muscle_group TEXT NOT NULL, movement TEXT NOT NULL, machine_hint TEXT NOT NULL, icon TEXT NOT NULL, sets INTEGER NOT NULL CHECK(sets > 0), reps INTEGER NOT NULL CHECK(reps > 0), PRIMARY KEY(routine_id, position))';

  static Future<GymStore> open({String? databasePath}) async {
    final desktop = Platform.isLinux || Platform.isWindows;
    if (desktop) ffi.sqfliteFfiInit();
    if (databasePath == null) {
      final dir = await getApplicationSupportDirectory();
      await dir.create(recursive: true);
      databasePath = p.join(dir.path, 'gym_log.sqlite');
    }
    final factory = desktop ? ffi.databaseFactoryFfi : databaseFactory;
    final db = await factory.openDatabase(
      databasePath,
      options: OpenDatabaseOptions(
        version: 3,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) async {
          await db.execute(
            "CREATE TABLE machines (id TEXT PRIMARY KEY, name TEXT NOT NULL, muscle_group TEXT NOT NULL DEFAULT 'Otro', photo BLOB, icon TEXT NOT NULL DEFAULT 'pesas')",
          );
          await db.execute(exerciseSchema);
          await db.execute('CREATE TABLE workout_sets $setSchema');
          await db.execute(
            "CREATE TABLE routines (id TEXT PRIMARY KEY, name TEXT NOT NULL, day TEXT NOT NULL, movement TEXT NOT NULL DEFAULT 'Mixto', groups_json TEXT NOT NULL DEFAULT '[]')",
          );
          await db.execute('CREATE TABLE routine_exercises $planSchema');
          await _createVisuals(db);
        },
        onUpgrade: (db, old, _) async {
          if (old < 2) {
            await db.execute(
              "ALTER TABLE machines ADD COLUMN icon TEXT NOT NULL DEFAULT 'pesas'",
            );
            await db.execute(exerciseSchema);
            await db.execute(
              "INSERT INTO exercises (id, name, muscle_group, movement, machine_id, icon) SELECT id, name, muscle_group, 'Mixto', id, 'pesas' FROM machines",
            );
            await db.execute('CREATE TABLE workout_sets_v2 $legacySetSchema');
            await db.execute(
              'INSERT INTO workout_sets_v2 SELECT id, machine_id, kg, reps, date FROM workout_sets',
            );
            await db.execute('DROP TABLE workout_sets');
            await db.execute(
              'ALTER TABLE workout_sets_v2 RENAME TO workout_sets',
            );
            await db.execute(
              "ALTER TABLE routines ADD COLUMN movement TEXT NOT NULL DEFAULT 'Mixto'",
            );
            await db.execute(
              "ALTER TABLE routines ADD COLUMN groups_json TEXT NOT NULL DEFAULT '[]'",
            );
            await db.execute('CREATE TABLE routine_exercises_v2 $planSchema');
            await db.execute(
              "INSERT INTO routine_exercises_v2 SELECT r.routine_id, r.position, m.name, m.muscle_group, 'Mixto', m.name, 'pesas', r.sets, r.reps FROM routine_exercises r JOIN machines m ON m.id = r.machine_id",
            );
            await db.execute('DROP TABLE routine_exercises');
            await db.execute(
              'ALTER TABLE routine_exercises_v2 RENAME TO routine_exercises',
            );
            for (final r in await db.query('routines')) {
              final groups = await db.rawQuery(
                'SELECT DISTINCT muscle_group FROM routine_exercises WHERE routine_id = ?',
                [r['id']],
              );
              await db.update(
                'routines',
                {
                  'groups_json': jsonEncode(
                    groups.map((g) => g['muscle_group']).toList(),
                  ),
                },
                where: 'id = ?',
                whereArgs: [r['id']],
              );
            }
            await _createVisuals(db);
          }
          if (old < 3) {
            await db.execute('CREATE TABLE workout_sets_v3 $setSchema');
            await db.execute(
              'INSERT INTO workout_sets_v3 (id, exercise_id, kg, reps, date, machine_id) '
              'SELECT s.id, s.exercise_id, s.kg, s.reps, s.date, e.machine_id '
              'FROM workout_sets s JOIN exercises e ON e.id = s.exercise_id',
            );
            await db.execute('DROP TABLE workout_sets');
            await db.execute(
              'ALTER TABLE workout_sets_v3 RENAME TO workout_sets',
            );
            await db.execute(
              'CREATE INDEX sets_exercise_date ON workout_sets(exercise_id, date)',
            );
          }
        },
      ),
    );
    final store = GymStore(db);
    await store.load();
    return store;
  }

  static Future<void> _createVisuals(Database db) async {
    await db.execute(
      'CREATE TABLE machine_visuals (id TEXT PRIMARY KEY, machine_id TEXT NOT NULL REFERENCES machines(id) ON DELETE CASCADE, photo BLOB, icon TEXT NOT NULL)',
    );
    await db.execute('CREATE INDEX exercises_machine ON exercises(machine_id)');
    await db.execute(
      'CREATE INDEX sets_exercise_date ON workout_sets(exercise_id, date)',
    );
  }

  Future<void> load() async {
    final all = await db.transaction(
      (t) async => [
        await t.query('machines', orderBy: 'name'),
        await t.query('machine_visuals'),
        await t.query('exercises', orderBy: 'rowid DESC'),
        await t.query('workout_sets', orderBy: 'date DESC'),
        await t.query('routines', orderBy: 'rowid DESC'),
        await t.query('routine_exercises', orderBy: 'position'),
      ],
    );
    machines = all[0]
        .map(
          (m) => Machine(
            id: m['id'] as String,
            name: m['name'] as String,
            photo: m['photo'] as Uint8List?,
            icon: m['icon'] as String,
            visuals: all[1]
                .where((v) => v['machine_id'] == m['id'])
                .map(
                  (v) => Visual(
                    photo: v['photo'] as Uint8List?,
                    icon: v['icon'] as String,
                  ),
                )
                .toList(),
          ),
        )
        .toList();
    exercises = all[2]
        .map(
          (e) => Exercise(
            id: e['id'] as String,
            name: e['name'] as String,
            group: e['muscle_group'] as String,
            movement: e['movement'] as String,
            machineId: e['machine_id'] as String?,
            photo: e['photo'] as Uint8List?,
            icon: e['icon'] as String,
            sets: all[3]
                .where((s) => s['exercise_id'] == e['id'])
                .map(
                  (s) => WorkoutSet(
                    id: s['id'] as String,
                    kg: (s['kg'] as num?)?.toDouble(),
                    unit: LoadUnit.values.byName(s['unit'] as String),
                    machineId: s['machine_id'] as String?,
                    reps: s['reps'] as int,
                    date: DateTime.parse(s['date'] as String),
                  ),
                )
                .toList(),
          ),
        )
        .toList();
    routines = all[4]
        .map(
          (r) => Routine(
            id: r['id'] as String,
            name: r['name'] as String,
            day: r['day'] as String,
            movement: r['movement'] as String,
            groups: (jsonDecode(r['groups_json'] as String) as List)
                .cast<String>(),
            exercises: all[5]
                .where((e) => e['routine_id'] == r['id'])
                .map(
                  (e) => RoutineExercise(
                    name: e['name'] as String,
                    group: e['muscle_group'] as String,
                    movement: e['movement'] as String,
                    machineHint: e['machine_hint'] as String,
                    icon: e['icon'] as String,
                    sets: e['sets'] as int,
                    reps: e['reps'] as int,
                  ),
                )
                .toList(),
          ),
        )
        .toList();
    notifyListeners();
  }

  Machine? machine(String? id) => machines.where((m) => m.id == id).firstOrNull;
  List<Exercise> forMachine(String? id) =>
      exercises.where((e) => e.machineId == id).toList();
  List<Visual> visualsFor(Machine m) => [
    Visual(photo: m.photo, icon: m.icon),
    ...m.visuals,
    ...forMachine(m.id).map((e) => Visual(photo: e.photo, icon: e.icon)),
  ];
  double? machineRecord(String id) {
    return loadRecord(
      exercises.expand((e) => e.sets).where((s) => s.machineId == id),
    );
  }

  Future<void> putMachine(Machine m) async {
    await db.transaction((t) async {
      final row = {
        'id': m.id,
        'name': m.name,
        'photo': m.photo,
        'icon': m.icon,
      };
      if (await t.update('machines', row, where: 'id = ?', whereArgs: [m.id]) ==
          0) {
        await t.insert('machines', row);
      }
    });
    await load();
  }

  Future<void> putExercise(Exercise e, {WorkoutSet? firstSet}) async {
    await db.transaction((t) async {
      final row = {
        'id': e.id,
        'name': e.name,
        'muscle_group': e.group,
        'movement': e.movement,
        'machine_id': e.machineId,
        'photo': e.photo,
        'icon': e.icon,
      };
      if (await t.update(
            'exercises',
            row,
            where: 'id = ?',
            whereArgs: [e.id],
          ) ==
          0) {
        await t.insert('exercises', row);
      }
      if (firstSet != null) {
        await t.insert('workout_sets', _setRow(e.id, firstSet, e.machineId));
      }
    });
    await load();
  }

  Map<String, Object?> _setRow(
    String exerciseId,
    WorkoutSet s,
    String? machineId,
  ) => {
    'id': s.id,
    'exercise_id': exerciseId,
    'kg': s.kg,
    'unit': s.unit.name,
    'machine_id': machineId,
    'reps': s.reps,
    'date': s.date.toIso8601String(),
  };
  Future<void> addSet(String exerciseId, WorkoutSet s) async {
    await db.transaction((t) async {
      final existing = await t.query(
        'workout_sets',
        columns: ['machine_id'],
        where: 'id = ? AND exercise_id = ?',
        whereArgs: [s.id, exerciseId],
      );
      final equipment = existing.isNotEmpty
          ? existing.single
          : (await t.query(
              'exercises',
              columns: ['machine_id'],
              where: 'id = ?',
              whereArgs: [exerciseId],
            )).single;
      await t.insert(
        'workout_sets',
        _setRow(exerciseId, s, equipment['machine_id'] as String?),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
    await load();
  }

  Future<void> deleteSet(String id) async {
    await db.delete('workout_sets', where: 'id = ?', whereArgs: [id]);
    await load();
  }

  Future<void> deleteExercise(String id) async {
    await db.delete('exercises', where: 'id = ?', whereArgs: [id]);
    await load();
  }

  Future<void> assignMachine(String exerciseId, String? machineId) async {
    await db.update(
      'exercises',
      {'machine_id': machineId},
      where: 'id = ?',
      whereArgs: [exerciseId],
    );
    await load();
  }

  Future<void> deleteMachine(String id) async {
    await db.delete('machines', where: 'id = ?', whereArgs: [id]);
    await load();
  }

  Future<void> mergeMachines(String sourceId, String targetId) async {
    if (sourceId == targetId) throw ArgumentError('Elige otra máquina.');
    await db.transaction((t) async {
      final source = await t.query(
        'machines',
        where: 'id = ?',
        whereArgs: [sourceId],
      );
      final target = await t.query(
        'machines',
        where: 'id = ?',
        whereArgs: [targetId],
      );
      if (source.isEmpty || target.isEmpty) {
        throw StateError('Máquina inexistente');
      }
      await t.insert('machine_visuals', {
        'id': newId(),
        'machine_id': targetId,
        'photo': source.single['photo'],
        'icon': source.single['icon'],
      });
      await t.update(
        'machine_visuals',
        {'machine_id': targetId},
        where: 'machine_id = ?',
        whereArgs: [sourceId],
      );
      await t.update(
        'exercises',
        {'machine_id': targetId},
        where: 'machine_id = ?',
        whereArgs: [sourceId],
      );
      await t.update(
        'workout_sets',
        {'machine_id': targetId},
        where: 'machine_id = ?',
        whereArgs: [sourceId],
      );
      await t.delete('machines', where: 'id = ?', whereArgs: [sourceId]);
    });
    await load();
  }

  Future<void> _writeRoutine(Transaction t, Routine r) async {
    final row = {
      'id': r.id,
      'name': r.name,
      'day': r.day,
      'movement': r.movement,
      'groups_json': jsonEncode(r.groups),
    };
    if (await t.update('routines', row, where: 'id = ?', whereArgs: [r.id]) ==
        0) {
      await t.insert('routines', row);
    }
    await t.delete(
      'routine_exercises',
      where: 'routine_id = ?',
      whereArgs: [r.id],
    );
    for (final (i, e) in r.exercises.indexed) {
      await t.insert('routine_exercises', {
        'routine_id': r.id,
        'position': i,
        'name': e.name,
        'muscle_group': e.group,
        'movement': e.movement,
        'machine_hint': e.machineHint,
        'icon': e.icon,
        'sets': e.sets,
        'reps': e.reps,
      });
    }
  }

  Future<void> putRoutine(Routine r) async {
    await db.transaction((t) => _writeRoutine(t, r));
    await load();
  }

  Future<void> importRoutines(List<Routine> incoming) async {
    await db.transaction((t) async {
      for (final r in incoming) {
        await _writeRoutine(
          t,
          Routine(
            id: newId(),
            name: r.name,
            day: r.day,
            groups: r.groups,
            movement: r.movement,
            exercises: r.exercises,
          ),
        );
      }
    });
    await load();
  }

  Future<void> deleteRoutine(String id) async {
    await db.delete('routines', where: 'id = ?', whereArgs: [id]);
    await load();
  }
}
