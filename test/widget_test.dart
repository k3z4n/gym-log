import 'dart:convert';
import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_log/main.dart';
import 'package:gym_log/models.dart';
import 'package:gym_log/muscle_art.dart';
import 'package:gym_log/store.dart';

void main() {
  late Directory dir;
  late GymStore store;
  Future<void> setup(WidgetTester tester, {bool narrow = false}) async {
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('gym_ui_v2_');
      store = await GymStore.open(databasePath: '${dir.path}/ui.sqlite');
      final photo = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aawcAAAAASUVORK5CYII=',
      );
      await store.putMachine(
        Machine(id: 'm', name: 'Polea compartida', icon: 'polea', photo: photo),
      );
      await store.putExercise(
        Exercise(
          photo: photo,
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
    tester.view.physicalSize = narrow
        ? const Size(360, 740)
        : const Size(1000, 1800);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = narrow ? 1.3 : 1;
    addTearDown(() {
      tester.platformDispatcher.clearTextScaleFactorTestValue();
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

  testWidgets(
    'Mosaico conserva fotos y récords, y Progreso muestra el calendario',
    (tester) async {
      await setup(tester, narrow: true);
      expect(find.byType(Image), findsNWidgets(2));
      expect(find.text('1 de 7 días con entrenamiento'), findsOneWidget);
      expect(find.text('Récord · 40.5 kg × 10'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Extensión de tríceps')).dx,
        lessThan(tester.getTopLeft(find.text('Jalón al pecho')).dx),
      );
      await tester.ensureVisible(find.text('Jalón al pecho'));
      await tester.tap(find.text('Jalón al pecho'));
      await tester.pumpAndSettle();
      expect(find.text('Récord · 40.5 kg'), findsOneWidget);
      await tester.tap(find.text('Registrar serie'));
      await tester.pumpAndSettle();
      expect(find.text('Sin carga externa'), findsOneWidget);
      expect(find.text('Guardar'), findsOneWidget);
      expect(find.text('40.5'), findsOneWidget);
      expect(find.text('10'), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.text('Récord · 40.5 kg'))).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Filtros'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Listo'));
      await tester.pumpAndSettle();
      expect(find.text('Polea compartida'), findsOneWidget);
      expect(find.text('Jalón al pecho'), findsOneWidget);
      expect(find.text('Extensión de tríceps'), findsOneWidget);
      expect(find.byType(Image), findsNWidgets(2));
      await tester.tap(find.text('Progreso').last);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Mes anterior'), findsOneWidget);
      expect(find.byType(MuscleArt), findsWidgets);
      await tester.scrollUntilVisible(
        find.text('Mejor serie · 40.5 kg × 10'),
        180,
      );
      expect(find.text('Mejor serie · 40.5 kg × 10'), findsOneWidget);
      expect(find.text('Jalón al pecho · 1 serie'), findsOneWidget);
      expect(find.text('Ejercicio'), findsNothing);
      expect(find.textContaining('Semana del'), findsNothing);
      expect(tester.takeException(), isNull);
      await cleanup(tester);
    },
  );
  testWidgets(
    'Rutinas permite crear recomendaciones sin necesitar registros o equipos',
    (tester) async {
      await setup(tester);
      await tester.tap(find.text('Rutinas'));
      await tester.pumpAndSettle();
      expect(find.text('Mis rutinas'), findsOneWidget);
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
