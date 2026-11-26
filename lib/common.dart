import 'dart:io';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'models.dart';

const lime = Color(0xFFD6FA67);
const iconMap = <String, IconData>{
  'pesas': Icons.fitness_center,
  'polea': Icons.cable,
  'piernas': Icons.directions_walk,
  'pecho': Icons.accessibility_new,
  'espalda': Icons.airline_seat_recline_normal,
  'brazos': Icons.sports_martial_arts,
  'cuerpo': Icons.self_improvement,
  'remo': Icons.rowing,
};
IconData visualIcon(String name) => iconMap[name] ?? Icons.fitness_center;
String? requiredName(String? v) =>
    v == null || v.trim().isEmpty ? 'Escribe un nombre' : null;
String? positiveInt(String? v) =>
    (int.tryParse(v ?? '') ?? 0) <= 0 || (int.tryParse(v ?? '') ?? 0) > 1000
    ? 'Usa un entero entre 1 y 1000'
    : null;
String? validKg(String? v) {
  final n = double.tryParse((v ?? '').replaceAll(',', '.'));
  return n == null || !n.isFinite || n < 0
      ? 'Ingresa un peso válido (0 o mayor)'
      : null;
}

void showError(
  BuildContext context,
  Object error,
) => ScaffoldMessenger.of(context).showSnackBar(
  SnackBar(
    content: Text(
      error is FormatException
          ? error.message
          : 'No se pudo completar la acción. Revisa los permisos y el espacio disponible.',
    ),
  ),
);
void message(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
Future<bool> confirm(
  BuildContext context,
  String title,
  String text, {
  String action = 'Eliminar',
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;
Future<T?> openPage<T>(BuildContext context, Widget page) =>
    Navigator.push<T>(context, MaterialPageRoute(builder: (_) => page));
Widget pageBody(List<Widget> children, {GlobalKey<FormState>? form}) {
  final list = ListView(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
    children: children,
  );
  return Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 850),
      child: form == null ? list : Form(key: form, child: list),
    ),
  );
}

const gap = SizedBox(height: 16);

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.text,
    this.icon = Icons.fitness_center,
  });
  final String title, text;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
    child: Column(
      children: [
        Icon(icon, color: lime, size: 50),
        gap,
        Text(
          title,
          style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
          textAlign: TextAlign.center,
        ),
        gap,
        Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.grey),
        ),
      ],
    ),
  );
}

class VisualTile extends StatelessWidget {
  const VisualTile({super.key, required this.visual});
  final Visual visual;
  @override
  Widget build(BuildContext context) => visual.photo != null
      ? Image.memory(
          visual.photo!,
          fit: BoxFit.cover,
          errorBuilder: (_, e, st) => Center(
            child: Icon(visualIcon(visual.icon), size: 48, color: lime),
          ),
        )
      : ColoredBox(
          color: const Color(0xFF2B3427),
          child: Center(
            child: Icon(visualIcon(visual.icon), size: 48, color: lime),
          ),
        );
}

class VisualCollage extends StatelessWidget {
  const VisualCollage({
    super.key,
    required this.visuals,
    this.height = 190,
    this.record,
  });
  final List<Visual> visuals;
  final double height;
  final double? record;
  @override
  Widget build(BuildContext context) {
    final unique = <Visual>[];
    final keys = <String>{};
    for (final v in visuals) {
      final key = v.photo == null
          ? 'icon:${v.icon}'
          : 'photo:${v.photo!.length}:${Object.hashAll(v.photo!)}';
      if (keys.add(key)) unique.add(v);
    }
    if (unique.isEmpty) unique.add(const Visual());
    final displayed = unique.take(4).toList();
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Row(
            children: displayed
                .map(
                  (v) => Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(1),
                      child: VisualTile(visual: v),
                    ),
                  ),
                )
                .toList(),
          ),
          if (record != null) ...[
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.center,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Colors.black87],
                ),
              ),
            ),
            Positioned(
              bottom: 12,
              left: 14,
              right: 14,
              child: Text(
                'Récord · ${weight(record!)} kg',
                style: const TextStyle(
                  color: lime,
                  fontWeight: FontWeight.w800,
                  fontSize: 20,
                ),
              ),
            ),
          ],
          if (unique.length > 4)
            Positioned(
              top: 10,
              right: 10,
              child: Chip(label: Text('+${unique.length - 4}')),
            ),
        ],
      ),
    );
  }
}

class VisualPicker extends StatefulWidget {
  const VisualPicker({
    super.key,
    required this.photo,
    required this.icon,
    required this.onChanged,
  });
  final Uint8List? photo;
  final String icon;
  final void Function(Uint8List?, String) onChanged;
  @override
  State<VisualPicker> createState() => _VisualPickerState();
}

class _VisualPickerState extends State<VisualPicker> {
  bool busy = false;
  Future<void> pick(ImageSource source) async {
    setState(() => busy = true);
    try {
      final image = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 75,
      );
      final bytes = await image?.readAsBytes();
      if (mounted && bytes != null) widget.onChanged(bytes, widget.icon);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: VisualCollage(
          visuals: [Visual(photo: widget.photo, icon: widget.icon)],
          height: 150,
        ),
      ),
      gap,
      const Text('Foto opcional · También puedes elegir un icono'),
      const SizedBox(height: 8),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: visualIcons
            .map(
              (i) => Tooltip(
                message: i,
                child: ChoiceChip(
                  label: Icon(visualIcon(i)),
                  selected: widget.icon == i && widget.photo == null,
                  onSelected: busy ? null : (_) => widget.onChanged(null, i),
                ),
              ),
            )
            .toList(),
      ),
      Wrap(
        spacing: 12,
        children: [
          if (Platform.isAndroid || Platform.isIOS)
            TextButton.icon(
              onPressed: busy ? null : () => pick(ImageSource.camera),
              icon: const Icon(Icons.camera_alt_outlined),
              label: const Text('Tomar foto'),
            ),
          TextButton.icon(
            onPressed: busy ? null : () => pick(ImageSource.gallery),
            icon: const Icon(Icons.photo_library_outlined),
            label: Text(busy ? 'Abriendo…' : 'Elegir foto'),
          ),
          if (widget.photo != null)
            TextButton(
              onPressed: busy
                  ? null
                  : () => widget.onChanged(null, widget.icon),
              child: const Text('Usar icono'),
            ),
        ],
      ),
    ],
  );
}
