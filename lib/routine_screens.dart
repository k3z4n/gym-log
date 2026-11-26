import 'package:material_ui/material_ui.dart';
import 'common.dart';
import 'models.dart';
import 'store.dart';
import 'exercise_screens.dart';
import 'transfer.dart';

class RoutineCard extends StatelessWidget {
  const RoutineCard({super.key, required this.routine, required this.onTap});
  final Routine routine;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 14),
    child: ListTile(
      contentPadding: const EdgeInsets.all(18),
      leading: const CircleAvatar(child: Icon(Icons.playlist_add_check)),
      title: Text(
        routine.name,
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
      subtitle: Text(
        '${routine.movement} · ${routine.groups.join(', ')}\n${routine.day} · ${routine.exercises.length} ejercicios',
      ),
      isThreeLine: true,
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    ),
  );
}

class RoutineEditor extends StatefulWidget {
  const RoutineEditor({super.key, required this.store, this.routine});
  final GymStore store;
  final Routine? routine;
  @override
  State<RoutineEditor> createState() => _RoutineEditorState();
}

class _RoutineEditorState extends State<RoutineEditor> {
  final form = GlobalKey<FormState>();
  late final name = TextEditingController(text: widget.routine?.name);
  late String day = widget.routine?.day ?? 'Sin día fijo';
  late String movement = widget.routine?.movement ?? 'Mixto';
  late final Set<String> groups = {...?widget.routine?.groups};
  late final List<RoutineExercise> exercises = [...?widget.routine?.exercises];
  bool busy = false;
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.routine == null ? 'Nueva rutina' : 'Editar rutina'),
    ),
    body: pageBody([
      const Text(
        'Planifica qué harás en el gimnasio. Las recomendaciones incluyen ejercicios y objetivos de series y repeticiones, sin indicar peso.',
      ),
      gap,
      TextFormField(
        controller: name,
        validator: requiredName,
        maxLength: 80,
        decoration: const InputDecoration(labelText: 'Nombre de la rutina'),
      ),
      gap,
      DropdownButtonFormField<String>(
        initialValue: day,
        decoration: const InputDecoration(labelText: 'Día'),
        items: weekDays
            .map((d) => DropdownMenuItem(value: d, child: Text(d)))
            .toList(),
        onChanged: (v) => setState(() => day = v!),
      ),
      gap,
      DropdownButtonFormField<String>(
        initialValue: movement,
        decoration: const InputDecoration(labelText: 'Enfoque de movimiento'),
        items: movements
            .map((d) => DropdownMenuItem(value: d, child: Text(d)))
            .toList(),
        onChanged: (v) => setState(() => movement = v!),
      ),
      gap,
      const Text(
        'Grupos musculares',
        style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
      ),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: muscleGroups
            .map(
              (g) => FilterChip(
                label: Text(g),
                selected: groups.contains(g),
                onSelected: (selected) => setState(() {
                  if (selected) {
                    groups.add(g);
                  } else {
                    groups.remove(g);
                  }
                }),
              ),
            )
            .toList(),
      ),
      gap,
      const Text(
        'Ejercicios recomendados',
        style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
      ),
      const Text('Puedes crearlos aunque todavía no los hayas realizado.'),
      gap,
      ...exercises.asMap().entries.map((entry) {
        final e = entry.value, i = entry.key;
        return Card(
          child: ListTile(
            leading: Icon(visualIcon(e.icon), color: lime),
            title: Text('${i + 1}. ${e.name}'),
            subtitle: Text(
              '${e.group} · ${e.movement}\n${e.sets} series × ${e.reps} repeticiones',
            ),
            isThreeLine: true,
            onTap: busy
                ? null
                : () async {
                    final updated = await showDialog<RoutineExercise>(
                      context: context,
                      builder: (_) =>
                          PlanExerciseDialog(store: widget.store, initial: e),
                    );
                    if (updated != null && mounted) {
                      setState(() {
                        exercises[i] = updated;
                        groups.add(updated.group);
                      });
                    }
                  },
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Subir ejercicio',
                  icon: const Icon(Icons.arrow_upward, size: 18),
                  onPressed: busy || i == 0
                      ? null
                      : () => setState(() {
                          exercises.removeAt(i);
                          exercises.insert(i - 1, e);
                        }),
                ),
                IconButton(
                  tooltip: 'Quitar ejercicio',
                  icon: const Icon(Icons.close),
                  onPressed: busy
                      ? null
                      : () => setState(() => exercises.removeAt(i)),
                ),
              ],
            ),
          ),
        );
      }),
      OutlinedButton.icon(
        onPressed: busy
            ? null
            : () async {
                final e = await showDialog<RoutineExercise>(
                  context: context,
                  builder: (_) => PlanExerciseDialog(store: widget.store),
                );
                if (e != null && mounted) {
                  setState(() {
                    exercises.add(e);
                    groups.add(e.group);
                  });
                }
              },
        icon: const Icon(Icons.add),
        label: const Text('Añadir recomendación'),
      ),
      gap,
      FilledButton.icon(
        onPressed: busy
            ? null
            : () async {
                if (!form.currentState!.validate()) return;
                if (groups.isEmpty || exercises.isEmpty) {
                  message(
                    context,
                    'Elige al menos un grupo muscular y añade un ejercicio.',
                  );
                  return;
                }
                final missing = exercises
                    .map((e) => e.group)
                    .where((g) => !groups.contains(g))
                    .toSet();
                if (missing.isNotEmpty) {
                  message(
                    context,
                    'Incluye también estos grupos: ${missing.join(', ')}.',
                  );
                  return;
                }
                setState(() => busy = true);
                try {
                  await widget.store.putRoutine(
                    Routine(
                      id: widget.routine?.id ?? newId(),
                      name: name.text.trim(),
                      day: day,
                      movement: movement,
                      groups: groups.toList(),
                      exercises: [...exercises],
                    ),
                  );
                  if (context.mounted) Navigator.pop(context);
                } catch (error) {
                  if (context.mounted) showError(context, error);
                } finally {
                  if (mounted) setState(() => busy = false);
                }
              },
        icon: const Icon(Icons.check),
        label: Text(busy ? 'Guardando…' : 'Guardar rutina'),
      ),
    ], form: form),
  );
}

class PlanExerciseDialog extends StatefulWidget {
  const PlanExerciseDialog({super.key, required this.store, this.initial});
  final GymStore store;
  final RoutineExercise? initial;
  @override
  State<PlanExerciseDialog> createState() => _PlanExerciseDialogState();
}

class _PlanExerciseDialogState extends State<PlanExerciseDialog> {
  final form = GlobalKey<FormState>();
  late final name = TextEditingController(text: widget.initial?.name);
  late final machine = TextEditingController(text: widget.initial?.machineHint);
  late final sets = TextEditingController(text: '${widget.initial?.sets ?? 3}');
  late final reps = TextEditingController(
    text: '${widget.initial?.reps ?? 10}',
  );
  late String group = widget.initial?.group ?? 'Pecho';
  late String movement = widget.initial?.movement ?? 'Mixto';
  late String icon = widget.initial?.icon ?? 'pesas';
  @override
  void dispose() {
    name.dispose();
    machine.dispose();
    sets.dispose();
    reps.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Ejercicio recomendado'),
    content: SizedBox(
      width: 470,
      child: SingleChildScrollView(
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.store.exercises.isNotEmpty &&
                  widget.initial == null) ...[
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Copiar de un ejercicio realizado',
                  ),
                  items: widget.store.exercises
                      .map(
                        (e) => DropdownMenuItem(
                          value: e.id,
                          child: Text(e.name, overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
                  onChanged: (id) {
                    final e = widget.store.exercises.firstWhere(
                      (e) => e.id == id,
                    );
                    setState(() {
                      name.text = e.name;
                      machine.text =
                          widget.store.machine(e.machineId)?.name ?? '';
                      group = e.group;
                      movement = e.movement;
                      icon = e.icon;
                    });
                  },
                ),
                gap,
              ],
              TextFormField(
                controller: name,
                validator: requiredName,
                maxLength: 80,
                decoration: const InputDecoration(
                  labelText: 'Nombre del ejercicio',
                ),
              ),
              gap,
              DropdownButtonFormField<String>(
                key: ValueKey('group-$group'),
                initialValue: group,
                decoration: const InputDecoration(labelText: 'Grupo muscular'),
                items: muscleGroups
                    .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                    .toList(),
                onChanged: (v) => setState(() => group = v!),
              ),
              gap,
              DropdownButtonFormField<String>(
                key: ValueKey('movement-$movement'),
                initialValue: movement,
                decoration: const InputDecoration(labelText: 'Movimiento'),
                items: movements
                    .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                    .toList(),
                onChanged: (v) => setState(() => movement = v!),
              ),
              gap,
              TextFormField(
                controller: machine,
                maxLength: 80,
                decoration: const InputDecoration(
                  labelText: 'Equipo sugerido (opcional)',
                ),
              ),
              gap,
              DropdownButtonFormField<String>(
                key: ValueKey('icon-$icon'),
                initialValue: icon,
                decoration: const InputDecoration(labelText: 'Icono'),
                items: visualIcons
                    .map(
                      (i) => DropdownMenuItem(
                        value: i,
                        child: Row(
                          children: [
                            Icon(visualIcon(i)),
                            const SizedBox(width: 8),
                            Text(i),
                          ],
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => icon = v!),
              ),
              gap,
              TextFormField(
                controller: sets,
                validator: positiveInt,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Series objetivo'),
              ),
              gap,
              TextFormField(
                controller: reps,
                validator: positiveInt,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Repeticiones por serie',
                ),
              ),
              gap,
              const Text(
                'El peso se registra cuando realices el ejercicio, no en la rutina.',
                style: TextStyle(color: Colors.grey),
              ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: () {
          if (form.currentState!.validate()) {
            Navigator.pop(
              context,
              RoutineExercise(
                name: name.text.trim(),
                group: group,
                movement: movement,
                machineHint: machine.text.trim(),
                icon: icon,
                sets: int.parse(sets.text),
                reps: int.parse(reps.text),
              ),
            );
          }
        },
        child: const Text('Listo'),
      ),
    ],
  );
}

Future<void> registerRecommendation(
  BuildContext context,
  GymStore store,
  RoutineExercise recommended,
) async {
  final matches = store.exercises
      .where(
        (e) =>
            e.name.toLowerCase().trim() ==
                recommended.name.toLowerCase().trim() &&
            e.group == recommended.group &&
            e.movement == recommended.movement,
      )
      .toList();
  if (matches.isEmpty) {
    await openPage(
      context,
      ExerciseEditor(store: store, recommendation: recommended),
    );
    return;
  }
  final selected = await showDialog<String>(
    context: context,
    builder: (c) => SimpleDialog(
      title: const Text('¿Dónde hiciste el ejercicio?'),
      children: [
        ...matches.map(
          (e) => SimpleDialogOption(
            onPressed: () => Navigator.pop(c, e.id),
            child: Text(
              '${e.name}\n${store.machine(e.machineId)?.name ?? 'Sin máquina / peso libre'}',
            ),
          ),
        ),
        SimpleDialogOption(
          onPressed: () => Navigator.pop(c, 'new'),
          child: const Text('Registrar en otra máquina o como ejercicio nuevo'),
        ),
      ],
    ),
  );
  if (selected == null || !context.mounted) return;
  if (selected == 'new') {
    await openPage(
      context,
      ExerciseEditor(store: store, recommendation: recommended),
    );
  } else {
    await openPage(
      context,
      ExercisePage(
        store: store,
        exerciseId: selected,
        targetReps: recommended.reps,
      ),
    );
  }
}

class RoutinePage extends StatelessWidget {
  const RoutinePage({super.key, required this.store, required this.routineId});
  final GymStore store;
  final String routineId;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final r = store.routines.where((r) => r.id == routineId).firstOrNull;
      if (r == null) {
        return Scaffold(
          appBar: AppBar(),
          body: const Center(child: Text('Rutina eliminada')),
        );
      }
      return Scaffold(
        appBar: AppBar(
          title: Text(r.name),
          actions: [
            IconButton(
              tooltip: 'Exportar rutina',
              icon: const Icon(Icons.file_download_outlined),
              onPressed: () async {
                try {
                  await saveExport(
                    context,
                    RoutineFormat.encode([r]),
                    'rutina_gym_log.json',
                    'application/json',
                  );
                } catch (error) {
                  if (context.mounted) showError(context, error);
                }
              },
            ),
            IconButton(
              tooltip: 'Editar rutina',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () =>
                  openPage(context, RoutineEditor(store: store, routine: r)),
            ),
            IconButton(
              tooltip: 'Eliminar rutina',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                if (!await confirm(
                  context,
                  '¿Eliminar rutina?',
                  'Los ejercicios realizados y sus series se conservarán.',
                )) {
                  return;
                }
                try {
                  await store.deleteRoutine(r.id);
                  if (context.mounted) Navigator.pop(context);
                } catch (error) {
                  if (context.mounted) showError(context, error);
                }
              },
            ),
          ],
        ),
        body: pageBody([
          Text('${r.day} · ${r.movement}', style: const TextStyle(color: lime)),
          gap,
          Text(
            r.groups.join(' · '),
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          gap,
          const Text(
            'Tu plan para el gimnasio',
            style: TextStyle(fontSize: 27, fontWeight: FontWeight.bold),
          ),
          const Text(
            'Objetivos de ejercicios, series y repeticiones. Sin recomendaciones de peso.',
          ),
          gap,
          ...r.exercises.asMap().entries.map((entry) {
            final e = entry.value;
            return Card(
              margin: const EdgeInsets.only(bottom: 16),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(visualIcon(e.icon), color: lime),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            '${entry.key + 1}. ${e.name}',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    gap,
                    Text('${e.group} · ${e.movement}'),
                    Text('${e.sets} series × ${e.reps} repeticiones'),
                    if (e.machineHint.isNotEmpty)
                      Text(
                        'Equipo sugerido: ${e.machineHint}',
                        style: const TextStyle(color: Colors.grey),
                      ),
                    gap,
                    FilledButton.tonalIcon(
                      onPressed: () =>
                          registerRecommendation(context, store, e),
                      icon: const Icon(Icons.add),
                      label: const Text('Registrar lo realizado'),
                    ),
                  ],
                ),
              ),
            );
          }),
        ]),
      );
    },
  );
}

Future<void> importRoutinesUi(BuildContext context, GymStore store) async {
  try {
    final incoming = await pickRoutinesFile();
    if (incoming == null || !context.mounted) return;
    final approved = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Importar ${incoming.length} rutinas'),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Text(
              '${incoming.map((r) => '• ${r.name} · ${r.movement} · ${r.exercises.length} ejercicios').join('\n')}\n\nSe añadirán como copias nuevas. No se modificará tu historial.',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Importar'),
          ),
        ],
      ),
    );
    if (approved != true) return;
    await store.importRoutines(incoming);
    if (context.mounted) {
      message(
        context,
        '${incoming.length} rutinas importadas. Puedes editarlas.',
      );
    }
  } catch (error) {
    if (context.mounted) showError(context, error);
  }
}
