import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_log/models.dart';
import 'package:gym_log/store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory dir;
  late GymStore store;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('gym_log_v2_');
    store = await GymStore.open(databasePath: '${dir.path}/test.sqlite');
  });
  tearDown(() async {
    await store.db.close();
    store.dispose();
    await dir.delete(recursive: true);
  });
  Future<void> seed() async {
    await store.putMachine(
      const Machine(id: 'm', name: 'Polea', icon: 'polea'),
    );
    await store.putExercise(
      const Exercise(
        id: 'e1',
        name: 'Jalón',
        group: 'Espalda',
        movement: 'Jalar',
        machineId: 'm',
        icon: 'espalda',
      ),
      firstSet: WorkoutSet(
        id: 's1',
        kg: 40,
        reps: 10,
        date: DateTime(2026, 11, 14),
      ),
    );
    await store.putExercise(
      const Exercise(
        id: 'e2',
        name: 'Tríceps',
        group: 'Tríceps',
        movement: 'Empujar',
        machineId: 'm',
        icon: 'brazos',
      ),
      firstSet: WorkoutSet(
        id: 's2',
        kg: 20,
        reps: 12,
        date: DateTime(2026, 11, 15),
      ),
    );
  }

  test(
    'SQLite conserva ejercicios distintos, iconos, fotos y series del mismo equipo',
    () async {
      await seed();
      await store.putMachine(
        Machine(
          id: 'm',
          name: 'Polea',
          icon: 'polea',
          photo: Uint8List.fromList([1, 2, 3]),
        ),
      );
      await store.putExercise(
        Exercise(
          id: 'e1',
          name: 'Jalón al pecho',
          group: 'Espalda',
          movement: 'Jalar',
          machineId: 'm',
          photo: Uint8List.fromList([4, 5]),
          icon: 'espalda',
        ),
      );
      final path = store.db.path;
      await store.db.close();
      store.dispose();
      store = await GymStore.open(databasePath: path);
      expect(store.forMachine('m').length, 2);
      expect(store.machines.single.photo, [1, 2, 3]);
      expect(store.exercises.firstWhere((e) => e.id == 'e1').photo, [4, 5]);
      expect(store.machineRecord('m'), 40);
      expect(store.exercises.firstWhere((e) => e.id == 'e2').record, 20);
      expect(
        store.visualsFor(store.machines.single).map((v) => v.icon),
        containsAll(['polea', 'espalda', 'brazos']),
      );
    },
  );
  test(
    'unir máquinas conserva las imágenes, iconos e identidades de sus ejercicios',
    () async {
      await seed();
      await store.putMachine(
        Machine(
          id: 'm2',
          name: 'Polea duplicada',
          photo: Uint8List.fromList([8, 9]),
          icon: 'remo',
        ),
      );
      await store.assignMachine('e2', 'm2');
      await store.mergeMachines('m2', 'm');
      expect(store.machines.length, 1);
      expect(store.forMachine('m').length, 2);
      expect(store.exercises.map((e) => e.id), containsAll(['e1', 'e2']));
      expect(store.machines.single.visuals.single.photo, [8, 9]);
      expect(store.machines.single.visuals.single.icon, 'remo');
      expect(store.machineRecord('m'), 40);
      await expectLater(store.mergeMachines('m', 'm'), throwsArgumentError);
    },
  );
  test(
    'borrar equipo conserva ejercicios y series; borrar ejercicio conserva plan',
    () async {
      await seed();
      await store.putRoutine(
        const Routine(
          id: 'r',
          name: 'Jalar',
          groups: ['Espalda'],
          movement: 'Jalar',
          exercises: [
            RoutineExercise(
              name: 'Jalón',
              group: 'Espalda',
              movement: 'Jalar',
              machineHint: 'Polea',
            ),
          ],
        ),
      );
      await store.deleteMachine('m');
      expect(store.exercises.every((e) => e.machineId == null), isTrue);
      expect(store.exercises.fold<int>(0, (n, e) => n + e.sets.length), 2);
      await store.deleteExercise('e1');
      expect((await store.db.query('workout_sets')).length, 1);
      expect(store.routines.single.exercises.single.name, 'Jalón');
      await store.deleteRoutine('r');
      expect(store.exercises.single.sets.length, 1);
    },
  );
  test(
    'conserva carga opcional, unidad y equipo al editar una serie',
    () async {
      await seed();
      final date = DateTime(2026, 11, 16);
      await store.addSet(
        'e1',
        WorkoutSet(id: 'unloaded', kg: null, reps: 15, date: date),
      );
      var exercise = store.exercises.firstWhere((e) => e.id == 'e1');
      expect(exercise.sets.first.kg, isNull);
      expect(exercise.startingSet(10)?.id, 's1');
      expect(exercise.startingSet(11), isNull);

      await store.assignMachine('e1', null);
      const kg = 45 * LoadUnit.kgPerLb;
      await store.addSet(
        'e1',
        WorkoutSet(
          id: 'unloaded',
          kg: kg,
          unit: LoadUnit.lb,
          reps: 15,
          date: date,
        ),
      );
      exercise = store.exercises.firstWhere((e) => e.id == 'e1');
      expect(exercise.startingSet(10), isNull);
      expect(exercise.sets.first.machineId, 'm');
      expect(exercise.sets.first.unit, LoadUnit.lb);
      expect(exercise.sets.first.kg, kg);
    },
  );

  test('editar o borrar serie recalcula los récords', () async {
    await seed();
    await store.addSet(
      'e1',
      WorkoutSet(id: 's3', kg: 50, reps: 8, date: DateTime.now()),
    );
    expect(store.machineRecord('m'), 50);
    await store.addSet(
      'e1',
      WorkoutSet(id: 's3', kg: 30, reps: 8, date: DateTime.now()),
    );
    expect(store.machineRecord('m'), 40);
    await store.deleteSet('s1');
    expect(store.machineRecord('m'), 30);
    await store.deleteSet('s3');
    expect(store.exercises.firstWhere((e) => e.id == 'e1').record, isNull);
    expect(store.machineRecord('m'), 20);
  });
  test('importar rutinas es atómico y crea copias sin sobrescribir', () async {
    const r = Routine(
      id: 'r',
      name: 'Plan',
      groups: ['Pecho'],
      exercises: [RoutineExercise(name: 'Press', group: 'Pecho')],
    );
    await store.putRoutine(r);
    await store.importRoutines([r]);
    expect(store.routines.length, 2);
    expect(store.routines.map((r) => r.id).toSet().length, 2);
    const invalid = Routine(
      id: 'bad',
      name: 'Error',
      groups: ['Pecho'],
      exercises: [RoutineExercise(name: 'Press', group: 'Pecho', sets: -1)],
    );
    await expectLater(store.importRoutines([r, invalid]), throwsException);
    expect((await store.db.query('routines')).length, 2);
    expect(store.exercises, isEmpty);
  });
  test('migración v1 a v3 conserva foto, historial y planes existentes', () async {
    await store.db.close();
    store.dispose();
    final oldPath = '${dir.path}/legacy.sqlite';
    final legacy = await databaseFactoryFfi.openDatabase(
      oldPath,
      options: OpenDatabaseOptions(
        version: 1,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE machines (id TEXT PRIMARY KEY, name TEXT NOT NULL, muscle_group TEXT NOT NULL, photo BLOB)',
          );
          await db.execute(
            'CREATE TABLE workout_sets (id TEXT PRIMARY KEY, machine_id TEXT NOT NULL REFERENCES machines(id) ON DELETE CASCADE, kg REAL NOT NULL, reps INTEGER NOT NULL, date TEXT NOT NULL)',
          );
          await db.execute(
            'CREATE TABLE routines (id TEXT PRIMARY KEY, name TEXT NOT NULL, day TEXT NOT NULL)',
          );
          await db.execute(
            'CREATE TABLE routine_exercises (routine_id TEXT NOT NULL REFERENCES routines(id) ON DELETE CASCADE, machine_id TEXT NOT NULL REFERENCES machines(id) ON DELETE CASCADE, position INTEGER NOT NULL, sets INTEGER NOT NULL, reps INTEGER NOT NULL, PRIMARY KEY(routine_id, position))',
          );
          await db.insert('machines', {
            'id': 'old',
            'name': 'Prensa',
            'muscle_group': 'Piernas',
            'photo': Uint8List.fromList([1, 2, 3]),
          });
          await db.insert('workout_sets', {
            'id': 'set',
            'machine_id': 'old',
            'kg': 80.5,
            'reps': 10,
            'date': DateTime(2026, 11, 14).toIso8601String(),
          });
          await db.insert('routines', {
            'id': 'plan',
            'name': 'Piernas A',
            'day': 'Lunes',
          });
          await db.insert('routine_exercises', {
            'routine_id': 'plan',
            'machine_id': 'old',
            'position': 0,
            'sets': 3,
            'reps': 10,
          });
        },
      ),
    );
    await legacy.close();
    store = await GymStore.open(databasePath: oldPath);
    expect(await store.db.getVersion(), 3);
    expect(store.machines.single.photo, [1, 2, 3]);
    expect(store.exercises.single.machineId, 'old');
    expect(store.exercises.single.sets.single.kg, 80.5);
    expect(store.routines.single.exercises.single.name, 'Prensa');
    expect(store.routines.single.exercises.single.machineHint, 'Prensa');
    expect(store.routines.single.groups, ['Piernas']);
    expect(await store.db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
    await store.deleteMachine('old');
    expect(store.exercises.single.record, 80.5);
  });
}
