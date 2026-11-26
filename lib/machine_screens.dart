import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'common.dart';
import 'models.dart';
import 'store.dart';
import 'exercise_screens.dart';
import 'transfer.dart';

class MachineEditor extends StatefulWidget {
  const MachineEditor({super.key, required this.store, this.machine});
  final GymStore store;
  final Machine? machine;
  @override
  State<MachineEditor> createState() => _MachineEditorState();
}

class _MachineEditorState extends State<MachineEditor> {
  final form = GlobalKey<FormState>();
  late final name = TextEditingController(text: widget.machine?.name);
  late Uint8List? photo = widget.machine?.photo;
  late String icon = widget.machine?.icon ?? 'pesas';
  bool busy = false;
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.machine == null ? 'Nueva máquina' : 'Editar máquina'),
    ),
    body: pageBody([
      const Text(
        'Un mismo equipo puede usarse para varios ejercicios. Su foto o icono se comparte con todos.',
      ),
      gap,
      TextFormField(
        controller: name,
        validator: requiredName,
        maxLength: 80,
        decoration: const InputDecoration(
          labelText: 'Nombre del equipo',
          hintText: 'Ej. Polea multifunción',
        ),
      ),
      gap,
      VisualPicker(
        photo: photo,
        icon: icon,
        onChanged: (p, i) => setState(() {
          photo = p;
          icon = i;
        }),
      ),
      gap,
      FilledButton(
        onPressed: busy
            ? null
            : () async {
                if (!form.currentState!.validate()) return;
                setState(() => busy = true);
                final id = widget.machine?.id ?? newId();
                try {
                  await widget.store.putMachine(
                    Machine(
                      id: id,
                      name: name.text.trim(),
                      photo: photo,
                      icon: icon,
                    ),
                  );
                  if (context.mounted) Navigator.pop(context, id);
                } catch (error) {
                  if (context.mounted) showError(context, error);
                } finally {
                  if (mounted) setState(() => busy = false);
                }
              },
        child: Text(busy ? 'Guardando…' : 'Guardar máquina'),
      ),
    ], form: form),
  );
}

class MachineCard extends StatelessWidget {
  const MachineCard({super.key, required this.store, required this.machine});
  final GymStore store;
  final Machine machine;
  @override
  Widget build(BuildContext context) {
    final entries = store.forMachine(machine.id);
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () =>
            openPage(context, MachinePage(store: store, machineId: machine.id)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            VisualCollage(
              visuals: store.visualsFor(machine),
              record: store.machineRecord(machine.id),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    machine.name,
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    '${entries.length} ejercicios · ${entries.fold<int>(0, (n, e) => n + e.sets.length)} series',
                  ),
                  if (entries.isNotEmpty)
                    Text(
                      entries.map((e) => e.name).join(' · '),
                      style: const TextStyle(color: Colors.grey),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MachinesPage extends StatelessWidget {
  const MachinesPage({super.key, required this.store});
  final GymStore store;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) => Scaffold(
      appBar: AppBar(title: const Text('Máquinas y equipos')),
      body: pageBody([
        const Text(
          'Agrupa tus ejercicios por el equipo que usaste. Puedes unir máquinas duplicadas conservando sus fotos e iconos.',
        ),
        gap,
        if (store.machines.isEmpty)
          const EmptyState(
            title: 'Registra tus equipos',
            text:
                'Una máquina puede tener varios ejercicios. No hace falta una foto.',
          ),
        ...store.machines.map((m) => MachineCard(store: store, machine: m)),
      ]),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => openPage(context, MachineEditor(store: store)),
        icon: const Icon(Icons.add),
        label: const Text('Nueva máquina'),
      ),
    ),
  );
}

class MachinePage extends StatelessWidget {
  const MachinePage({super.key, required this.store, required this.machineId});
  final GymStore store;
  final String machineId;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final m = store.machine(machineId);
      if (m == null) {
        return Scaffold(
          appBar: AppBar(),
          body: const Center(child: Text('Máquina unida o eliminada')),
        );
      }
      final entries = store.forMachine(m.id);
      return Scaffold(
        appBar: AppBar(
          title: Text(m.name),
          actions: [
            IconButton(
              tooltip: 'Exportar historial de la máquina',
              icon: const Icon(Icons.file_download_outlined),
              onPressed: () async {
                try {
                  await saveExport(
                    context,
                    historyCsv(store, machineId: m.id),
                    'historial_maquina.csv',
                    'text/csv',
                  );
                } catch (e) {
                  if (context.mounted) showError(context, e);
                }
              },
            ),
            PopupMenuButton<String>(
              onSelected: (action) async {
                if (action == 'edit') {
                  await openPage(
                    context,
                    MachineEditor(store: store, machine: m),
                  );
                  return;
                }
                if (action == 'merge') {
                  final choices = store.machines
                      .where((x) => x.id != m.id)
                      .toList();
                  if (choices.isEmpty) {
                    message(context, 'Necesitas otra máquina para unirlas.');
                    return;
                  }
                  final targetId = await showDialog<String>(
                    context: context,
                    builder: (c) => SimpleDialog(
                      title: const Text('Unir con otra máquina'),
                      children: choices
                          .map(
                            (x) => SimpleDialogOption(
                              onPressed: () => Navigator.pop(c, x.id),
                              child: Text(x.name),
                            ),
                          )
                          .toList(),
                    ),
                  );
                  if (targetId == null || !context.mounted) return;
                  final target = store.machine(targetId)!;
                  if (!await confirm(
                    context,
                    '¿Unir máquinas?',
                    'Los ejercicios, series, fotos e iconos de ${m.name} pasarán a ${target.name}. Los ejercicios conservarán su identidad.',
                    action: 'Unir',
                  )) {
                    return;
                  }
                  try {
                    await store.mergeMachines(m.id, targetId);
                    if (context.mounted) Navigator.pop(context);
                  } catch (e) {
                    if (context.mounted) showError(context, e);
                  }
                }
                if (action == 'delete' && context.mounted) {
                  if (!await confirm(
                    context,
                    '¿Eliminar máquina?',
                    'Sus ejercicios y series se conservarán como “Sin máquina”.',
                  )) {
                    return;
                  }
                  try {
                    await store.deleteMachine(m.id);
                    if (context.mounted) Navigator.pop(context);
                  } catch (e) {
                    if (context.mounted) showError(context, e);
                  }
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('Editar máquina')),
                PopupMenuItem(
                  value: 'merge',
                  child: Text('Unir con otra máquina'),
                ),
                PopupMenuItem(value: 'delete', child: Text('Eliminar máquina')),
              ],
            ),
          ],
        ),
        body: pageBody([
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: VisualCollage(
              visuals: store.visualsFor(m),
              record: store.machineRecord(m.id),
              height: 230,
            ),
          ),
          gap,
          const Text(
            'Fotos e iconos de este equipo',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
          ),
          const Text(
            'Las imágenes de los ejercicios se reúnen aquí; cada ejercicio mantiene sus propios registros.',
          ),
          gap,
          SizedBox(
            height: 90,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: store
                  .visualsFor(m)
                  .map(
                    (v) => SizedBox(
                      width: 95,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: VisualTile(visual: v),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          gap,
          const Text(
            'Ejercicios realizados',
            style: TextStyle(fontSize: 25, fontWeight: FontWeight.bold),
          ),
          gap,
          if (entries.isEmpty)
            const EmptyState(
              title: 'Este equipo aún no tiene ejercicios',
              text:
                  'Registra un ejercicio o asigna uno existente a esta máquina.',
            ),
          ...entries.map((e) => ExerciseCard(store: store, exercise: e)),
        ]),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => openPage(
            context,
            ExerciseEditor(store: store, initialMachineId: m.id),
          ),
          icon: const Icon(Icons.add),
          label: const Text('Registrar ejercicio'),
        ),
      );
    },
  );
}
