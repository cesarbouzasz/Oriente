import 'package:flutter/material.dart';

import '../db/encrypted_database.dart';
import '../db/orientation_repository.dart';
import '../models/orientation_models.dart';

class ServiceTypesPage extends StatefulWidget {
  const ServiceTypesPage({required this.database, super.key});
  final EncryptedDatabase database;
  @override
  State<ServiceTypesPage> createState() => _ServiceTypesPageState();
}

class _ServiceTypesPageState extends State<ServiceTypesPage> {
  late final _repo = OrientationRepository(widget.database);

  Future<void> _edit([OrientationServiceType? current]) async {
    final name = TextEditingController(text: current?.name ?? '');
    final duration = TextEditingController(text: '${current?.durationMinutes ?? 60}');
    final reminder = TextEditingController(text: '${current?.reminderMinutes ?? 60}');
    var confidential = current?.confidential ?? true;
    final ok = await showDialog<bool>(context: context, builder: (context) => StatefulBuilder(builder: (context, setDialog) => AlertDialog(
      title: Text(current == null ? 'Nuevo tipo de sesión' : 'Editar tipo de sesión'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Define una plantilla reutilizable para entrevistas, seguimientos, reuniones y valoraciones.'),
        const SizedBox(height: 12),
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Nombre del servicio')),
        TextField(controller: duration, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Duración en minutos')),
        TextField(controller: reminder, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Recordatorio en minutos')),
        SwitchListTile(contentPadding: EdgeInsets.zero, value: confidential, title: const Text('Tratamiento confidencial'), onChanged: (value) => setDialog(() => confidential = value)),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Guardar'))],
    ))) ?? false;
    if (ok && name.text.trim().isNotEmpty) {
      final minutes = int.tryParse(duration.text) ?? 60;
      final reminderMinutes = int.tryParse(reminder.text) ?? 60;
      if (current == null) {
        _repo.createServiceType(name: name.text, durationMinutes: minutes, reminderMinutes: reminderMinutes, confidential: confidential);
      } else {
        _repo.updateServiceType(id: current.id, name: name.text, durationMinutes: minutes, reminderMinutes: reminderMinutes, confidential: confidential);
      }
      if (mounted) setState(() {});
    }
    name.dispose(); duration.dispose(); reminder.dispose();
  }

  Future<void> _delete(OrientationServiceType item) async {
    final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(title: const Text('Borrar tipo de sesión'), content: Text('¿Borrar “${item.name}”? Las fichas ya creadas no se eliminarán.'), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Borrar'))])) ?? false;
    if (confirmed) { _repo.deleteServiceType(item.id); if (mounted) setState(() {}); }
  }

  @override
  Widget build(BuildContext context) {
    final items = _repo.serviceTypes();
    return Scaffold(appBar: AppBar(title: const Text('Tipos de sesión'), leading: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back)), actions: [IconButton(onPressed: () => _edit(), icon: const Icon(Icons.add))]), body: ListView(padding: const EdgeInsets.all(20), children: [Card(child: const Padding(padding: EdgeInsets.all(16), child: Text('Los tipos de sesión son plantillas internas: entrevista inicial, seguimiento, reunión familiar o valoración. Puedes añadir, editar y borrar sus valores.'))), const SizedBox(height: 12), ...items.map((item) => Card(child: ListTile(leading: const Icon(Icons.tune), title: Text(item.name), subtitle: Text('${item.durationMinutes} min · recordatorio ${item.reminderMinutes} min · ${item.confidential ? 'Confidencial' : 'Normal'}'), trailing: Wrap(spacing: 4, children: [IconButton(onPressed: () => _edit(item), icon: const Icon(Icons.edit_outlined), tooltip: 'Editar'), IconButton(onPressed: () => _delete(item), icon: const Icon(Icons.delete_outline), tooltip: 'Borrar')])))), FilledButton.icon(onPressed: () => _edit(), icon: const Icon(Icons.add), label: const Text('Añadir tipo de sesión'))]));
  }
}
