import 'muscle_art.dart';
import 'load_input.dart';
import 'package:material_ui/material_ui.dart';
import 'common.dart';
import 'models.dart';
import 'store.dart';
import 'machine_screens.dart';
import 'transfer.dart';

class ExerciseCard extends StatelessWidget {
  const ExerciseCard({super.key, required this.store, required this.exercise});
  final GymStore store;
  final Exercise exercise;
  @override
  Widget build(BuildContext context) {
    final e = exercise;
    return ListTile(
      title: Text(e.name),
      subtitle: Text(
        '${e.group} · ${store.machine(e.machineId)?.name ?? 'Peso libre / sin máquina'}',
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () =>
          openPage(context, ExercisePage(store: store, exerciseId: e.id)),
    );
  }
}

class ExerciseMosaic extends StatelessWidget {
  const ExerciseMosaic({
    super.key,
    required this.store,
    required this.exercises,
    this.machineImages = true,
  });
  final GymStore store;
  final Iterable<Exercise> exercises;
  final bool machineImages;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= 650
          ? 3
          : constraints.maxWidth >= 290
          ? 2
          : 1;
      final width = (constraints.maxWidth - 12 * (columns - 1)) / columns;
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final e in exercises)
            SizedBox(
              width: width,
              child: _ExerciseTile(
                store: store,
                exercise: e,
                machineImages: machineImages,
              ),
            ),
        ],
      );
    },
  );
}

class _ExerciseTile extends StatelessWidget {
  const _ExerciseTile({
    required this.store,
    required this.exercise,
    required this.machineImages,
  });
  final GymStore store;
  final Exercise exercise;
  final bool machineImages;

  @override
  Widget build(BuildContext context) {
    final e = exercise;
    final machine = store.machine(e.machineId);
    final photo = e.photo ?? (machineImages ? machine?.photo : null);
    final best = e.sets.fold<WorkoutSet?>(null, (best, set) {
      if ((set.kg ?? 0) <= 0) return best;
      if (best == null ||
          set.kg! > best.kg! ||
          (set.kg == best.kg && set.reps > best.reps)) {
        return set;
      }
      return best;
    });
    final unloaded = e.sets
        .where((s) => s.kg == null)
        .fold<int>(0, (best, s) => s.reps > best ? s.reps : best);
    final record = best == null
        ? (unloaded > 0 ? 'Mejor serie · $unloaded rep.' : null)
        : 'Récord · ${weight(best.kg!)} kg × ${best.reps}';
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () =>
            openPage(context, ExercisePage(store: store, exerciseId: e.id)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 92,
              child: photo == null
                  ? ColoredBox(
                      color: Theme.of(context).colorScheme.surfaceContainerHigh,
                      child: Center(
                        child: SizedBox.square(
                          dimension: 60,
                          child: MuscleArt(group: e.group),
                        ),
                      ),
                    )
                  : VisualTile(
                      visual: Visual(photo: photo, icon: e.icon),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    e.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(e.group, style: Theme.of(context).textTheme.bodySmall),
                  if (record != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      record,
                      style: Theme.of(
                        context,
                      ).textTheme.labelMedium?.copyWith(color: lime),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ExerciseEditor extends StatefulWidget {
  const ExerciseEditor({
    super.key,
    required this.store,
    this.exercise,
    this.recommendation,
    this.initialMachineId,
  });
  final GymStore store;
  final Exercise? exercise;
  final RoutineExercise? recommendation;
  final String? initialMachineId;
  @override
  State<ExerciseEditor> createState() => _ExerciseEditorState();
}

class _ExerciseEditorState extends State<ExerciseEditor> {
  final form = GlobalKey<FormState>();
  late final name = TextEditingController(
    text: widget.exercise?.name ?? widget.recommendation?.name,
  );
  final load = LoadDraft();
  late final reps = TextEditingController(
    text: '${widget.recommendation?.reps ?? 10}',
  );
  late String group =
      widget.exercise?.group ?? widget.recommendation?.group ?? 'Piernas';
  late String movement =
      widget.exercise?.movement ?? widget.recommendation?.movement ?? 'Mixto';
  late String? machineId =
      widget.exercise?.machineId ?? widget.initialMachineId;
  late final String icon =
      widget.exercise?.icon ?? widget.recommendation?.icon ?? 'pesas';
  bool busy = false;
  @override
  void dispose() {
    name.dispose();
    load.dispose();
    reps.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.exercise == null ? 'Registrar ejercicio' : 'Editar ejercicio',
      ),
    ),
    body: pageBody([
      TextFormField(
        controller: name,
        validator: requiredName,
        maxLength: 80,
        decoration: const InputDecoration(
          labelText: 'Ejercicio realizado',
          hintText: 'Ej. Jalón al pecho',
        ),
      ),
      gap,
      DropdownButtonFormField<String>(
        initialValue: group,
        decoration: const InputDecoration(labelText: 'Grupo muscular'),
        items: muscleGroups
            .map((g) => DropdownMenuItem(value: g, child: Text(g)))
            .toList(),
        onChanged: (v) => setState(() => group = v!),
      ),
      gap,
      DropdownButtonFormField<String>(
        initialValue: movement,
        decoration: const InputDecoration(labelText: 'Tipo de movimiento'),
        items: movements
            .map((g) => DropdownMenuItem(value: g, child: Text(g)))
            .toList(),
        onChanged: (v) => setState(() => movement = v!),
      ),
      gap,
      ListenableBuilder(
        listenable: widget.store,
        builder: (context, _) => DropdownButtonFormField<String>(
          key: ValueKey(machineId),
          initialValue: machineId ?? '',
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Máquina utilizada'),
          items: [
            const DropdownMenuItem(
              value: '',
              child: Text('Sin máquina / peso libre'),
            ),
            ...widget.store.machines.map(
              (m) => DropdownMenuItem(
                value: m.id,
                child: Text(m.name, overflow: TextOverflow.ellipsis),
              ),
            ),
          ],
          onChanged: (v) => setState(() => machineId = v == '' ? null : v),
        ),
      ),
      TextButton.icon(
        onPressed: busy
            ? null
            : () async {
                final id = await openPage<String>(
                  context,
                  MachineEditor(store: widget.store),
                );
                if (id != null && mounted) setState(() => machineId = id);
              },
        icon: const Icon(Icons.add),
        label: const Text('Registrar otra máquina'),
      ),
      gap,
      if (widget.recommendation?.machineHint.isNotEmpty ?? false)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Text(
            'Equipo sugerido: ${widget.recommendation!.machineHint}. Elige el equipo que realmente usaste.',
            style: const TextStyle(color: Colors.grey),
          ),
        ),
      if (widget.exercise == null) ...[
        const Text(
          'Primera serie realizada',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
        gap,
        TextFormField(
          controller: reps,
          validator: positiveInt,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Repeticiones realizadas',
          ),
        ),
        gap,
        LoadInput(draft: load),
        gap,
      ],
      FilledButton.icon(
        onPressed: busy
            ? null
            : () async {
                if (!form.currentState!.validate()) return;
                setState(() => busy = true);
                final id = widget.exercise?.id ?? newId();
                try {
                  await widget.store.putExercise(
                    Exercise(
                      id: id,
                      name: name.text.trim(),
                      group: group,
                      movement: movement,
                      machineId: machineId,
                      photo: widget.exercise?.photo,
                      icon: icon,
                    ),
                    firstSet: widget.exercise == null
                        ? WorkoutSet(
                            id: newId(),
                            kg: load.kg,
                            unit: load.unit,
                            reps: int.parse(reps.text),
                            date: DateTime.now(),
                          )
                        : null,
                  );
                  if (context.mounted) Navigator.pop(context);
                } catch (e) {
                  if (context.mounted) showError(context, e);
                } finally {
                  if (mounted) setState(() => busy = false);
                }
              },
        icon: const Icon(Icons.check),
        label: Text(
          busy
              ? 'Guardando…'
              : widget.exercise == null
              ? 'Guardar ejercicio y serie'
              : 'Guardar cambios',
        ),
      ),
    ], form: form),
  );
}

class ExercisePage extends StatelessWidget {
  const ExercisePage({
    super.key,
    required this.store,
    required this.exerciseId,
    this.targetReps,
  });
  final GymStore store;
  final String exerciseId;
  final int? targetReps;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final e = store.exercises.where((e) => e.id == exerciseId).firstOrNull;
      if (e == null) {
        return Scaffold(
          appBar: AppBar(),
          body: const Center(child: Text('Ejercicio eliminado')),
        );
      }
      return Scaffold(
        appBar: AppBar(
          title: Text(e.name),
          actions: [
            IconButton(
              tooltip: 'Exportar historial del ejercicio',
              icon: const Icon(Icons.file_download_outlined),
              onPressed: () async {
                try {
                  await saveExport(
                    context,
                    historyCsv(store, exerciseId: e.id),
                    'historial_ejercicio.csv',
                    'text/csv',
                  );
                } catch (error) {
                  if (context.mounted) showError(context, error);
                }
              },
            ),
            IconButton(
              tooltip: 'Editar ejercicio',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () =>
                  openPage(context, ExerciseEditor(store: store, exercise: e)),
            ),
            IconButton(
              tooltip: 'Eliminar ejercicio',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                if (!await confirm(
                  context,
                  '¿Eliminar ejercicio?',
                  'Se eliminarán este ejercicio y sus series. La máquina y las rutinas se conservarán.',
                )) {
                  return;
                }
                try {
                  await store.deleteExercise(e.id);
                  if (context.mounted) Navigator.pop(context);
                } catch (error) {
                  if (context.mounted) showError(context, error);
                }
              },
            ),
          ],
        ),
        body: pageBody([
          if (e.photo != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                height: 160,
                child: VisualTile(
                  visual: Visual(photo: e.photo, icon: e.icon),
                ),
              ),
            ),
            gap,
          ],
          Text('${e.group} · ${e.movement}'),
          if (e.record case final record?)
            Text('Récord · ${weight(record)} kg'),
          if (store.machine(e.machineId) case final m?)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(visualIcon(m.icon)),
              title: Text(m.name),
              trailing: const Icon(Icons.chevron_right),
              onTap: () =>
                  openPage(context, MachinePage(store: store, machineId: m.id)),
            )
          else
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text('Sin máquina / peso libre'),
            ),
          const Text(
            'Series realizadas',
            style: TextStyle(fontSize: 25, fontWeight: FontWeight.bold),
          ),
          gap,
          if (e.sets.isEmpty)
            const EmptyState(
              title: 'Todavía no hay series',
              text: 'Registra el peso y las repeticiones que realizaste.',
            ),
          DaySetHistory(
            store: store,
            entries: [for (final set in e.sets) (exercise: e, set: set)],
          ),
        ]),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) =>
                SetDialog(store: store, exercise: e, targetReps: targetReps),
          ),
          icon: const Icon(Icons.add),
          label: const Text('Registrar serie'),
        ),
      );
    },
  );
}

class DaySetHistory extends StatelessWidget {
  const DaySetHistory({
    super.key,
    required this.store,
    required this.entries,
    this.showExercise = false,
  });

  final GymStore store;
  final List<({Exercise exercise, WorkoutSet set})> entries;
  final bool showExercise;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final days = <DateTime, List<({Exercise exercise, WorkoutSet set})>>{};
    for (final entry in entries) {
      final day = DateUtils.dateOnly(entry.set.date.toLocal());
      days.putIfAbsent(day, () => []).add(entry);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final day in days.entries) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              localizations.formatFullDate(day.key),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          for (final entry in day.value)
            _HistorySetTile(
              store: store,
              exercise: entry.exercise,
              set: entry.set,
              showExercise: showExercise,
            ),
        ],
      ],
    );
  }
}

class _HistorySetTile extends StatelessWidget {
  const _HistorySetTile({
    required this.store,
    required this.exercise,
    required this.set,
    required this.showExercise,
  });
  final GymStore store;
  final Exercise exercise;
  final WorkoutSet set;
  final bool showExercise;

  @override
  Widget build(BuildContext context) {
    final load = set.kg == null ? 'Sin carga externa' : loadLabel(set.kg!);
    final time = MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(set.date.toLocal()),
      alwaysUse24HourFormat: true,
    );
    return Card(
      child: ListTile(
        leading: Icon(
          set.kg != null && set.kg == exercise.record
              ? Icons.emoji_events_outlined
              : Icons.fitness_center,
          color: lime,
        ),
        title: Text('$load × ${set.reps} repeticiones'),
        subtitle: Text(showExercise ? '${exercise.name} · $time' : time),
        onTap: () => showDialog<void>(
          context: context,
          builder: (_) =>
              SetDialog(store: store, exercise: exercise, existing: set),
        ),
        trailing: IconButton(
          tooltip: 'Eliminar serie',
          icon: const Icon(Icons.close),
          onPressed: () async {
            if (!await confirm(
              context,
              '¿Eliminar serie?',
              'Se recalculará el récord de este ejercicio y de su máquina.',
            )) {
              return;
            }
            try {
              await store.deleteSet(set.id);
            } catch (error) {
              if (context.mounted) showError(context, error);
            }
          },
        ),
      ),
    );
  }
}

class SetDialog extends StatefulWidget {
  const SetDialog({
    super.key,
    required this.store,
    required this.exercise,
    this.targetReps,
    this.existing,
  });
  final GymStore store;
  final Exercise exercise;
  final int? targetReps;
  final WorkoutSet? existing;
  @override
  State<SetDialog> createState() => _SetDialogState();
}

class _SetDialogState extends State<SetDialog> {
  final form = GlobalKey<FormState>();
  late final template =
      widget.existing ??
      widget.exercise.sets
          .where((set) => set.machineId == widget.exercise.machineId)
          .firstOrNull;
  late final load = LoadDraft(template);
  late final reps = TextEditingController(
    text: '${template?.reps ?? widget.targetReps ?? 10}',
  );
  late DateTime date = widget.existing?.date ?? DateTime.now();
  bool busy = false;
  @override
  void dispose() {
    load.dispose();
    reps.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.existing == null ? 'Registrar serie' : 'Editar serie'),
    content: SingleChildScrollView(
      child: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: reps,
              validator: positiveInt,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Repeticiones realizadas',
              ),
            ),
            gap,
            LoadInput(
              draft: load,
              exercise: widget.existing == null ? widget.exercise : null,
              reps: reps,
            ),
            gap,
            TextButton.icon(
              onPressed: busy
                  ? null
                  : () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: date,
                        firstDate: DateTime(2000),
                        lastDate: DateTime.now().add(const Duration(days: 1)),
                      );
                      if (picked == null || !context.mounted) return;
                      final time = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay.fromDateTime(date),
                      );
                      if (time != null && mounted) {
                        setState(
                          () => date = DateTime(
                            picked.year,
                            picked.month,
                            picked.day,
                            time.hour,
                            time.minute,
                          ),
                        );
                      }
                    },
              icon: const Icon(Icons.event),
              label: Text(dateLabel(date)),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: busy
            ? null
            : () async {
                if (!form.currentState!.validate()) return;
                setState(() => busy = true);
                try {
                  await widget.store.addSet(
                    widget.exercise.id,
                    WorkoutSet(
                      id: widget.existing?.id ?? newId(),
                      kg: load.kg,
                      unit: load.unit,
                      reps: int.parse(reps.text),
                      date: date,
                    ),
                  );
                  if (context.mounted) Navigator.pop(context);
                } catch (error) {
                  if (context.mounted) showError(context, error);
                } finally {
                  if (mounted) setState(() => busy = false);
                }
              },
        child: Text(busy ? 'Guardando…' : 'Guardar'),
      ),
    ],
  );
}
