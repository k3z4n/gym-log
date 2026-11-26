import 'progress.dart';
import 'package:material_ui/material_ui.dart';
import 'common.dart';
import 'models.dart';
import 'store.dart';
import 'exercise_screens.dart';
import 'machine_screens.dart';
import 'routine_screens.dart';
import 'transfer.dart';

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
      scaffoldBackgroundColor: const Color(0xFF111411),
      colorScheme: ColorScheme.fromSeed(
        seedColor: lime,
        brightness: Brightness.dark,
        primary: lime,
        surface: const Color(0xFF1C211C),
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
      final visible = s.exercises
          .where(
            (e) =>
                (groupFilter.isEmpty || e.group == groupFilter) &&
                (movementFilter.isEmpty || e.movement == movementFilter) &&
                '${e.name} ${s.machine(e.machineId)?.name ?? ''} ${e.group}'
                    .toLowerCase()
                    .contains(query.toLowerCase()),
          )
          .toList();
      final routines = s.routines
          .where(
            (r) =>
                (groupFilter.isEmpty || r.groups.contains(groupFilter)) &&
                (movementFilter.isEmpty || r.movement == movementFilter) &&
                r.name.toLowerCase().contains(query.toLowerCase()),
          )
          .toList();
      final groups = visible.map((e) => e.machineId).toSet();
      return Scaffold(
        appBar: AppBar(
          title: const Row(
            children: [
              Icon(Icons.fitness_center, color: lime),
              SizedBox(width: 10),
              Text(
                'GYM LOG',
                style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2),
              ),
            ],
          ),
          actions: [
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
                Text(
                  tab == 0 ? 'Lo que hiciste cuenta.' : 'Tu próxima sesión.',
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  tab == 0
                      ? 'Ejercicios realizados, cargas e historial por máquina.'
                      : 'Recomendaciones por grupo muscular y empujar o jalar. Sin indicar peso.',
                  style: const TextStyle(color: Colors.grey),
                ),
                gap,
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: lime,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _stat(
                          '${tab == 0 ? s.exercises.length : s.routines.length}',
                          tab == 0 ? 'EJERCICIOS' : 'RUTINAS',
                        ),
                      ),
                      Expanded(
                        child: _stat(
                          '${s.exercises.fold<int>(0, (n, e) => n + e.sets.length)}',
                          'SERIES REALIZADAS',
                        ),
                      ),
                      const Icon(
                        Icons.trending_up,
                        color: Colors.black,
                        size: 32,
                      ),
                    ],
                  ),
                ),
                gap,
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
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    SizedBox(
                      width: 180,
                      child: DropdownButtonFormField<String>(
                        key: ValueKey('groups-$groupFilter-$tab'),
                        initialValue: groupFilter,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Grupo muscular',
                          isDense: true,
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: '',
                            child: Text('Todos'),
                          ),
                          ...muscleGroups.map(
                            (g) => DropdownMenuItem(value: g, child: Text(g)),
                          ),
                        ],
                        onChanged: (v) => setState(() => groupFilter = v!),
                      ),
                    ),
                    SizedBox(
                      width: 170,
                      child: DropdownButtonFormField<String>(
                        key: ValueKey('moves-$movementFilter-$tab'),
                        initialValue: movementFilter,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Movimiento',
                          isDense: true,
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: '',
                            child: Text('Todos'),
                          ),
                          ...movements.map(
                            (g) => DropdownMenuItem(value: g, child: Text(g)),
                          ),
                        ],
                        onChanged: (v) => setState(() => movementFilter = v!),
                      ),
                    ),
                  ],
                ),
                gap,
                if (tab == 0) ...[
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Agrupar por máquina'),
                    subtitle: const Text(
                      'Reunir los ejercicios y sus fotos o iconos',
                    ),
                    value: byMachine,
                    onChanged: (v) => setState(() => byMachine = v),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: transferring ? null : exportHistory,
                      icon: const Icon(Icons.file_download_outlined),
                      label: const Text('Exportar historial completo'),
                    ),
                  ),
                  gap,
                  if (visible.isEmpty)
                    EmptyState(
                      title: s.exercises.isEmpty
                          ? 'Registra tu primer ejercicio'
                          : 'Sin resultados',
                      text: s.exercises.isEmpty
                          ? 'Elige una máquina o peso libre, un icono o foto, y registra lo que hiciste.'
                          : 'Cambia la búsqueda o los filtros.',
                    ),
                  if (!byMachine)
                    ...visible.map((e) => ExerciseCard(store: s, exercise: e))
                  else
                    ...groups.map((id) {
                      final entries = visible
                          .where((e) => e.machineId == id)
                          .toList();
                      final machine = s.machine(id);
                      return Card(
                        margin: const EdgeInsets.only(bottom: 16),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            VisualCollage(
                              visuals: machine == null
                                  ? entries
                                        .map(
                                          (e) => Visual(
                                            photo: e.photo,
                                            icon: e.icon,
                                          ),
                                        )
                                        .toList()
                                  : s.visualsFor(machine),
                              record: machine == null
                                  ? null
                                  : s.machineRecord(machine.id),
                            ),
                            ListTile(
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
                            ...entries.map(
                              (e) => ListTile(
                                leading: Icon(visualIcon(e.icon), color: lime),
                                title: Text(e.name),
                                subtitle: Text(
                                  '${e.group} · ${e.movement} · ${e.sets.length} series',
                                ),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () => openPage(
                                  context,
                                  ExercisePage(store: s, exerciseId: e.id),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                ] else ...[
                  Wrap(
                    spacing: 8,
                    children: [
                      TextButton.icon(
                        onPressed: transferring
                            ? null
                            : () => importRoutinesUi(context, s),
                        icon: const Icon(Icons.file_upload_outlined),
                        label: const Text('Importar'),
                      ),
                      TextButton.icon(
                        onPressed: transferring ? null : exportPlans,
                        icon: const Icon(Icons.file_download_outlined),
                        label: const Text('Exportar todas'),
                      ),
                    ],
                  ),
                  gap,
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
                  const Text(
                    'Plantillas editables por músculos y movimiento. No se añaden a tu historial hasta que registres lo realizado.',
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
  Widget _stat(String value, String label) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        value,
        style: const TextStyle(
          color: Colors.black,
          fontSize: 29,
          fontWeight: FontWeight.w900,
        ),
      ),
      Text(
        label,
        style: const TextStyle(
          color: Colors.black87,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 1,
        ),
      ),
    ],
  );
}
