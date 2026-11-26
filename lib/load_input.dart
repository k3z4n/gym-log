import 'package:material_ui/material_ui.dart';
import 'common.dart';
import 'models.dart';

class LoadDraft {
  LoadDraft([WorkoutSet? existing])
    : hasLoad = existing == null || existing.kg != null,
      unit = existing?.unit ?? LoadUnit.kg,
      _exactKg = existing?.kg {
    _writeText();
  }

  final text = TextEditingController();
  bool hasLoad;
  LoadUnit unit;
  double? _exactKg;

  double? get kg {
    if (!hasLoad) return null;
    final value = double.tryParse(text.text.replaceAll(',', '.'));
    return _exactKg ?? (value == null ? null : unit.toKg(value));
  }

  void _writeText() {
    text.text = _exactKg == null ? '' : weight(unit.fromKg(_exactKg!));
  }

  void setUnit(LoadUnit value) {
    final current = kg;
    unit = value;
    if (current != null && current.isFinite && current >= 0) {
      use(current);
    }
  }

  void use(double kg) {
    hasLoad = true;
    _exactKg = kg;
    _writeText();
  }

  void dispose() => text.dispose();
}

class LoadInput extends StatefulWidget {
  const LoadInput({super.key, required this.draft, this.exercise, this.reps});

  final LoadDraft draft;
  final Exercise? exercise;
  final TextEditingController? reps;

  @override
  State<LoadInput> createState() => _LoadInputState();
}

class _LoadInputState extends State<LoadInput> {
  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    final kg = draft.kg;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            draft.hasLoad ? 'Con carga externa' : 'Sin carga externa',
          ),
          value: draft.hasLoad,
          onChanged: (value) => setState(() => draft.hasLoad = value),
        ),
        if (draft.hasLoad) ...[
          DropdownButton<LoadUnit>(
            value: draft.unit,
            items: [
              for (final unit in LoadUnit.values)
                DropdownMenuItem(value: unit, child: Text(unit.name)),
            ],
            onChanged: (unit) => setState(() => draft.setUnit(unit!)),
          ),
          TextFormField(
            controller: draft.text,
            validator: validKg,
            onChanged: (_) => setState(() => draft._exactKg = null),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Peso realizado o lastre',
              suffixText: draft.unit.name,
            ),
          ),
          if (kg != null && kg.isFinite && kg >= 0) Text(loadLabel(kg)),
        ],
        if (widget.exercise case final exercise?)
          ValueListenableBuilder(
            valueListenable: widget.reps!,
            builder: (context, value, _) {
              final reference = exercise.startingSet(int.tryParse(value.text));
              if (reference == null) {
                return const Text(
                  'Aún no hay una referencia para estas repeticiones',
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Carga de partida sugerida · ${loadLabel(reference.kg!)}',
                  ),
                  Text(
                    '${reference.reps} repeticiones · ${dateLabel(reference.date)}',
                  ),
                  TextButton(
                    onPressed: () => setState(() => draft.use(reference.kg!)),
                    child: const Text('Usar carga'),
                  ),
                ],
              );
            },
          ),
      ],
    );
  }
}
