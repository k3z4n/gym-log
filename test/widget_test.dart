import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_log/main.dart';
import 'package:gym_log/models.dart';
import 'package:gym_log/store.dart';

void main() {
  late Directory dir;
  late GymStore store;
  Future<void> setup(WidgetTester tester) async {
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('gym_ui_v2_');
      store = await GymStore.open(databasePath: '${dir.path}/ui.sqlite');
      await store.putMachine(
        const Machine(id: 'm', name: 'Polea compartida', icon: 'polea'),
      );
      await store.putExercise(
        const Exercise(
          id: 'e',
          name: 'Jalón al pecho',
          group: 'Espalda',
          movement: 'Jalar',
          machineId: 'm',
          icon: 'espalda',
        ),
        firstSet: WorkoutSet(id: 's', kg: 40.5, reps: 10, date: DateTime.now()),
      );
      await store.putExercise(
        const Exercise(
          id: 'e2',
          name: 'Extensión de tríceps',
          group: 'Tríceps',
          movement: 'Empujar',
          machineId: 'm',
          icon: 'brazos',
        ),
        firstSet: WorkoutSet(id: 's2', kg: 20, reps: 12, date: DateTime.now()),
      );
    });
    tester.view.physicalSize = const Size(1000, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(GymApp(store: store));
    await tester.pumpAndSettle();
  }

  Future<void> cleanup(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      await store.db.close();
      store.dispose();
      await dir.delete(recursive: true);
    });
  }

  testWidgets('Ejercicios agrupa equipo compartido y muestra récord sin foto', (
    tester,
  ) async {
    await setup(tester);
    expect(find.text('Ejercicios'), findsOneWidget);
    expect(find.text('Récord · 40.5 kg'), findsOneWidget);
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    expect(find.text('Polea compartida'), findsOneWidget);
    expect(find.text('Jalón al pecho'), findsOneWidget);
    expect(find.text('Extensión de tríceps'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await cleanup(tester);
  });
  testWidgets(
    'Rutinas permite crear recomendaciones sin necesitar registros o equipos',
    (tester) async {
      await setup(tester);
      await tester.tap(find.text('Rutinas'));
      await tester.pumpAndSettle();
      expect(find.text('Mis rutinas'), findsOneWidget);
      expect(find.text('Importar'), findsOneWidget);
      await tester.tap(find.text('Nueva rutina'));
      await tester.pumpAndSettle();
      expect(find.text('Añadir recomendación'), findsOneWidget);
      await tester.ensureVisible(find.text('Añadir recomendación'));
      await tester.tap(find.text('Añadir recomendación'));
      await tester.pumpAndSettle();
      expect(find.text('Ejercicio recomendado'), findsOneWidget);
      expect(find.text('Series objetivo'), findsOneWidget);
      expect(find.text('Peso'), findsNothing);
      expect(tester.takeException(), isNull);
      await cleanup(tester);
    },
  );
}
