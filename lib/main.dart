import 'progress.dart';
import 'package:material_ui/material_ui.dart';
import 'common.dart';
import 'models.dart';
import 'store.dart';
import 'exercise_screens.dart';
import 'machine_screens.dart';
import 'routine_screens.dart';
import 'transfer.dart';
import 'training_summary.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    runApp(GymApp(store: await GymStore.open()));
  } catch (_) {
    runApp(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.storage_rounded, size: 48),
                  gap,
                  const Text(
                    'No se pudo abrir la base local. Tus datos no se han borrado.',
                  ),
                  gap,
                  FilledButton(
                    onPressed: main,
                    child: const Text('Reintentar'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class GymApp extends StatelessWidget {
  const GymApp({super.key, required this.store});
  final GymStore store;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Gym Log',
    debugShowCheckedModeBanner: false,
    locale: const Locale('es'),
    supportedLocales: const [Locale('es')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: const Color(0xFF151615),
      colorScheme: ColorScheme.fromSeed(
        seedColor: lime,
        brightness: Brightness.dark,
        primary: lime,
        surface: const Color(0xFF202220),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF111411),
        centerTitle: false,
      ),
    ),
    home: Home(store: store),
  );
}

class Home extends StatefulWidget {
  const Home({super.key, required this.store});
  final GymStore store;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int tab = 0;
  String query = '', groupFilter = '', movementFilter = '';
  bool byMachine = false;
  bool transferring = false;
  Future<void> exportHistory() async {
    setState(() => transferring = true);
    try {
      await saveExport(
        context,
        historyCsv(widget.store),
        'historial_gym_log.csv',
        'text/csv',
      );
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => transferring = false);
    }
  }

  Future<void> exportPlans() async {
    if (widget.store.routines.isEmpty) {
      message(context, 'Todavía no tienes rutinas para exportar.');
      return;
    }
    setState(() => transferring = true);
    try {
      await saveExport(
        context,
        RoutineFormat.encode(widget.store.routines),
        'rutinas_gym_log.json',
        'application/json',
      );
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => transferring = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.store,
    builder: (context, _) {
      final s = widget.store;
      final visible =
          s.exercises
              .where(
                (e) =>
                    (groupFilter.isEmpty || e.group == groupFilter) &&
                    (movementFilter.isEmpty || e.movement == movementFilter) &&
                    '${e.name} ${s.machine(e.machineId)?.name ?? ''} ${e.group}'
                        .toLowerCase()
                        .contains(query.toLowerCase()),
              )
              .indexed
              .toList()
            ..sort((a, b) {
              final first = a.$2.sets.firstOrNull?.date;
              final second = b.$2.sets.firstOrNull?.date;
              if (first == null && second != null) return 1;
              if (first != null && second == null) return -1;
              final order = first == null ? 0 : second!.compareTo(first);
              return order == 0 ? a.$1.compareTo(b.$1) : order;
            });
      final orderedExercises = visible.map((entry) => entry.$2).toList();
      final routines = s.routines
          .where(
            (r) =>
                (groupFilter.isEmpty || r.groups.contains(groupFilter)) &&
                (movementFilter.isEmpty || r.movement == movementFilter) &&
                r.name.toLowerCase().contains(query.toLowerCase()),
          )
          .toList();
      final groups = orderedExercises.map((e) => e.machineId).toSet();
      return Scaffold(
        appBar: AppBar(
          title: Text(['Ejercicios', 'Rutinas', 'Progreso'][tab]),
          actions: [
            if (tab != 2)
              IconButton(
                tooltip: 'Filtros',
                onPressed: showFilters,
                icon: Badge(
                  isLabelVisible:
                      groupFilter.isNotEmpty ||
                      movementFilter.isNotEmpty ||
                      (tab == 0 && byMachine),
                  child: const Icon(Icons.tune),
                ),
              ),
            IconButton(
              tooltip: 'Máquinas y equipos',
              icon: const Icon(Icons.category_outlined),
              onPressed: () => openPage(context, MachinesPage(store: s)),
            ),
            PopupMenuButton<String>(
              enabled: !transferring,
              onSelected: (a) async {
                if (a == 'history') await exportHistory();
                if (a == 'export') await exportPlans();
                if (a == 'import' && context.mounted) {
                  setState(() => transferring = true);
                  await importRoutinesUi(context, s);
                  if (mounted) setState(() => transferring = false);
                }
                if (a == 'storage' && context.mounted) {
                  showDialog<void>(
                    context: context,
                    builder: (c) => AlertDialog(
                      title: const Text('Todo queda en tu dispositivo'),
                      content: SelectableText(
                        'Ejercicios, máquinas, imágenes, series y rutinas se guardan localmente.\n\n${s.db.path}\n\nPuedes exportar el historial a CSV y tus rutinas a JSON. La app funciona sin conexión.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(c),
                          child: const Text('Entendido'),
                        ),
                      ],
                    ),
                  );
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'history',
                  child: Text('Exportar historial CSV'),
                ),
                PopupMenuItem(
                  value: 'export',
                  child: Text('Exportar todas las rutinas'),
                ),
                PopupMenuItem(
                  value: 'import',
                  child: Text('Importar rutinas JSON'),
                ),
                PopupMenuItem(
                  value: 'storage',
                  child: Text('Almacenamiento local'),
                ),
              ],
            ),
          ],
        ),
        body: tab == 2
            ? ProgressPage(store: s)
            : pageBody([
                if (tab == 0) ...[TrainingSummary(exercises: s.exercises), gap],
                TextField(
                  key: ValueKey('search-$tab'),
                  onChanged: (v) => setState(() => query = v),
                  decoration: InputDecoration(
                    hintText: tab == 0
                        ? 'Buscar ejercicio o máquina'
                        : 'Buscar rutina',
                    prefixIcon: const Icon(Icons.search),
                  ),
                ),
                gap,
                if (tab == 0) ...[
                  if (orderedExercises.isEmpty)
                    EmptyState(
                      title: s.exercises.isEmpty
                          ? 'Registra tu primer ejercicio'
                          : 'Sin resultados',
                      text: s.exercises.isEmpty
                          ? 'Añade un ejercicio y registra tu primera serie.'
                          : 'Cambia la búsqueda o los filtros.',
                    ),
                  if (!byMachine)
                    ExerciseMosaic(store: s, exercises: orderedExercises)
                  else
                    ...groups.map((id) {
                      final entries = orderedExercises
                          .where((e) => e.machineId == id)
                          .toList();
                      final machine = s.machine(id);
                      return Card(
                        margin: const EdgeInsets.only(bottom: 16),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ListTile(
                              leading: machine == null
                                  ? null
                                  : MachineThumbnail(machine: machine),
                              isThreeLine: false,
                              title: Text(
                                machine?.name ?? 'Sin máquina / peso libre',
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Text('${entries.length} ejercicios'),
                              trailing: machine == null
                                  ? null
                                  : const Icon(Icons.chevron_right),
                              onTap: machine == null
                                  ? null
                                  : () => openPage(
                                      context,
                                      MachinePage(
                                        store: s,
                                        machineId: machine.id,
                                      ),
                                    ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: ExerciseMosaic(
                                store: s,
                                exercises: entries,
                                machineImages: false,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                ] else ...[
                  const Text(
                    'Mis rutinas',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                  gap,
                  if (routines.isEmpty)
                    EmptyState(
                      title: s.routines.isEmpty
                          ? 'Prepara lo que harás'
                          : 'Sin resultados',
                      text:
                          'Crea una rutina, importa un archivo o personaliza una recomendación.',
                      icon: Icons.playlist_add,
                    ),
                  ...routines.map(
                    (r) => RoutineCard(
                      routine: r,
                      onTap: () => openPage(
                        context,
                        RoutinePage(store: s, routineId: r.id),
                      ),
                    ),
                  ),
                  gap,
                  const Text(
                    'Recomendaciones para personalizar',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                  gap,
                  ...recommendations
                      .where(
                        (r) =>
                            (groupFilter.isEmpty ||
                                r.groups.contains(groupFilter)) &&
                            (movementFilter.isEmpty ||
                                r.movement == movementFilter),
                      )
                      .map(
                        (r) => RoutineCard(
                          routine: r,
                          onTap: () => openPage(
                            context,
                            RoutineEditor(
                              store: s,
                              routine: Routine(
                                id: newId(),
                                name: r.name,
                                movement: r.movement,
                                groups: r.groups,
                                exercises: r.exercises,
                              ),
                            ),
                          ),
                        ),
                      ),
                ],
              ]),
        floatingActionButton: tab == 2
            ? null
            : FloatingActionButton.extended(
                onPressed: () => openPage(
                  context,
                  tab == 0 ? ExerciseEditor(store: s) : RoutineEditor(store: s),
                ),
                icon: const Icon(Icons.add),
                label: Text(tab == 0 ? 'Registrar ejercicio' : 'Nueva rutina'),
              ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) => setState(() {
            tab = i;
            query = '';
            groupFilter = '';
            movementFilter = '';
          }),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.fitness_center),
              label: 'Ejercicios',
            ),
            NavigationDestination(
              icon: Icon(Icons.calendar_month_outlined),
              label: 'Rutinas',
            ),
            NavigationDestination(
              icon: Icon(Icons.show_chart),
              label: 'Progreso',
            ),
          ],
        ),
      );
    },
  );

  Future<void> showFilters() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, refresh) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Filtros', style: Theme.of(context).textTheme.titleLarge),
                gap,
                filterField('Grupo muscular', muscleGroups, groupFilter, (
                  value,
                ) {
                  setState(() => groupFilter = value);
                  refresh(() {});
                }),
                gap,
                filterField('Movimiento', movements, movementFilter, (value) {
                  setState(() => movementFilter = value);
                  refresh(() {});
                }),
                if (tab == 0)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Agrupar por máquina'),
                    value: byMachine,
                    onChanged: (value) {
                      setState(() => byMachine = value);
                      refresh(() {});
                    },
                  ),
                gap,
                FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Listo'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget filterField(
    String label,
    List<String> options,
    String value,
    ValueChanged<String> onChanged,
  ) => DropdownButtonFormField<String>(
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      const DropdownMenuItem(value: '', child: Text('Todos')),
      for (final option in options)
        DropdownMenuItem(value: option, child: Text(option)),
    ],
    onChanged: (value) => onChanged(value!),
  );
}
