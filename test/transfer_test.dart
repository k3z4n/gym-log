import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_log/models.dart';
import 'package:gym_log/store.dart';
import 'package:gym_log/transfer.dart';

void main() {
  test(
    'rutinas se exportan/importan con orden y objetivos pero sin pesos ni IDs locales',
    () {
      const r = Routine(
        id: 'local',
        name: 'Día de empujar',
        groups: ['Pecho', 'Tríceps'],
        movement: 'Empujar',
        day: 'Lunes',
        exercises: [
          RoutineExercise(
            name: 'Press',
            group: 'Pecho',
            movement: 'Empujar',
            machineHint: 'Máquina A',
            sets: 4,
            reps: 12,
            icon: 'pecho',
          ),
          RoutineExercise(
            name: 'Tríceps',
            group: 'Tríceps',
            movement: 'Empujar',
          ),
        ],
      );
      final text = RoutineFormat.encode([r]);
      final parsed = RoutineFormat.decode(text).single;
      expect(parsed.toJson(), r.toJson());
      expect(parsed.id, isNot('local'));
      expect(text, isNot(contains('"kg"')));
      expect(text, isNot(contains('machineId')));
    },
  );
  test(
    'importación rechaza versión, tipos, números o peso prescrito inválidos',
    () {
      final valid =
          jsonDecode(RoutineFormat.encode(recommendations))
              as Map<String, dynamic>;
      expect(() => RoutineFormat.decode('{broken'), throwsFormatException);
      expect(
        () => RoutineFormat.decode(jsonEncode({...valid, 'version': 99})),
        throwsFormatException,
      );
      final r = valid['routines'][0];
      r['exercises'][0]['sets'] = 0;
      expect(
        () => RoutineFormat.decode(jsonEncode(valid)),
        throwsFormatException,
      );
      r['exercises'][0]['sets'] = 3;
      r['exercises'][0]['kg'] = 50;
      expect(
        () => RoutineFormat.decode(jsonEncode(valid)),
        throwsFormatException,
      );
      expect(
        () => RoutineFormat.decode(' ' * (2 * 1024 * 1024 + 1)),
        throwsFormatException,
      );
    },
  );
  test(
    'CSV incluye clasificaciones, comillas escapadas y filtro de máquina',
    () async {
      final dir = await Directory.systemTemp.createTemp('gym_csv_');
      final store = await GymStore.open(databasePath: '${dir.path}/csv.sqlite');
      try {
        await store.putMachine(const Machine(id: 'm', name: 'Polea, "A"'));
        await store.putExercise(
          const Exercise(
            id: 'e',
            name: '=Ejercicio',
            group: 'Espalda',
            movement: 'Jalar',
            machineId: 'm',
          ),
          firstSet: WorkoutSet(
            id: 's',
            kg: 25.5,
            reps: 12,
            date: DateTime(2026, 11, 14),
          ),
        );
        await store.putExercise(
          const Exercise(id: 'e2', name: 'Libre', group: 'Piernas'),
          firstSet: WorkoutSet(
            id: 's2',
            kg: 0,
            reps: 10,
            date: DateTime(2026, 11, 15),
          ),
        );
        final csv = historyCsv(store, machineId: 'm');
        expect(csv, contains('"Polea, ""A"""'));
        expect(csv, contains('"\'=Ejercicio"'));
        expect(csv, contains('"25.5","12"'));
        expect(csv, contains('"Espalda","Jalar"'));
        expect(csv, isNot(contains('Libre')));
        expect(historyCsv(store), contains('Libre'));
        expect(historyCsv(store, exerciseId: 'e2'), isNot(contains('Polea')));
      } finally {
        await store.db.close();
        store.dispose();
        await dir.delete(recursive: true);
      }
    },
  );
}
