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
    final ok = await showDialog<bool>(context: context, builder: (context) => StatefulBuilder(builder: (context, setDialog) => AlertDialog(title: Text(current == null ? 'Nuevo tipo de sesión' : 'Editar tipo de sesión'), content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [const Text('Plantilla reutilizable para entrevistas, seguimientos y valoraciones.'), const SizedBox(height: 12), TextField(controller: name, decoration: const InputDecoration(labelText: 'Nombre')), TextField(controller: duration, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Duración en minutos')), TextField(controller: reminder, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Recordatorio en minutos')), SwitchListTile(contentPadding: EdgeInsets.zero, value: confidential, title: const Text('Tratamiento confidencial'), onChanged: (value) => setDialog(() => confidential = value))])), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Guardar'))]))) ?? false;
    if (ok && name.text.trim().isNotEmpty) { final values = (int.tryParse(duration.text) ?? 60).clamp(1, 1440); final reminderValue = (int.tryParse(reminder.text) ?? 60).clamp(0, 10080); if (current == null) { _repo.createServiceType(name: name.text, durationMinutes: values, reminderMinutes: reminderValue, confidential: confidential); } else { _repo.updateServiceType(id: current.id, name: name.text, durationMinutes: values, reminderMinutes: reminderValue, confidential: confidential); } if (mounted) setState(() {}); }
    name.dispose(); duration.dispose(); reminder.dispose();
  }

  Future<void> _editField(String serviceTypeId, [ServiceFormField? current]) async {
    final label = TextEditingController(text: current?.label ?? '');
    final options = TextEditingController(text: current?.options ?? '');
    var type = current?.type ?? 'text';
    var requiredField = current?.required ?? false;
    var confidential = current?.confidential ?? true;
    final ok = await showDialog<bool>(context: context, builder: (context) => StatefulBuilder(builder: (context, setDialog) => AlertDialog(title: Text(current == null ? 'Nuevo campo' : 'Editar campo'), content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [TextField(controller: label, decoration: const InputDecoration(labelText: 'Etiqueta del campo')), DropdownButtonFormField<String>(value: type, decoration: const InputDecoration(labelText: 'Tipo'), items: const [DropdownMenuItem(value: 'text', child: Text('Texto')), DropdownMenuItem(value: 'multiline', child: Text('Texto largo')), DropdownMenuItem(value: 'boolean', child: Text('Sí / No')), DropdownMenuItem(value: 'date', child: Text('Fecha')), DropdownMenuItem(value: 'select', child: Text('Lista'))], onChanged: (value) { if (value != null) setDialog(() => type = value); }), TextField(controller: options, decoration: const InputDecoration(labelText: 'Opciones separadas por comas')), CheckboxListTile(contentPadding: EdgeInsets.zero, value: requiredField, title: const Text('Campo obligatorio'), onChanged: (value) => setDialog(() => requiredField = value ?? false)), CheckboxListTile(contentPadding: EdgeInsets.zero, value: confidential, title: const Text('Campo confidencial'), onChanged: (value) => setDialog(() => confidential = value ?? true))])), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Guardar'))]))) ?? false;
    if (ok && label.text.trim().isNotEmpty) { if (current == null) { _repo.addServiceField(serviceTypeId: serviceTypeId, label: label.text, type: type, required: requiredField, confidential: confidential, options: options.text); } else { _repo.updateServiceField(ServiceFormField(id: current.id, serviceTypeId: serviceTypeId, label: label.text, type: type, required: requiredField, confidential: confidential, options: options.text)); } if (mounted) setState(() {}); }
    label.dispose(); options.dispose();
  }

  Future<void> _deleteField(ServiceFormField field) async { final ok = await showDialog<bool>(context: context, builder: (context) => AlertDialog(title: const Text('Borrar campo'), content: Text('¿Borrar “${field.label}”?'), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Borrar'))])) ?? false; if (ok) { _repo.deleteServiceField(field.id); if (mounted) setState(() {}); } }
  Future<void> _delete(OrientationServiceType item) async { final ok = await showDialog<bool>(context: context, builder: (context) => AlertDialog(title: const Text('Borrar tipo de sesión'), content: Text('¿Borrar “${item.name}”?'), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Borrar'))])) ?? false; if (ok) { _repo.deleteServiceType(item.id); if (mounted) setState(() {}); } }

  @override
  Widget build(BuildContext context) {
    final items = _repo.serviceTypes();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tipos de sesión'),
        leading: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back)),
        actions: [IconButton(onPressed: () => _edit(), icon: const Icon(Icons.add))],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('Cada tipo de sesión puede tener duración, recordatorio y un formulario propio. Los campos se guardan en SQLCipher y sus cambios quedan auditados.'))),
          const SizedBox(height: 12),
          ...items.map((item) {
            final fields = _repo.serviceFields(item.id);
            return Card(
              child: ExpansionTile(
                leading: const Icon(Icons.tune),
                title: Text(item.name),
                subtitle: Text('${item.durationMinutes} min · recordatorio ${item.reminderMinutes} min · ${item.confidential ? 'Confidencial' : 'Normal'}'),
                trailing: Wrap(children: [
                  IconButton(onPressed: () => _edit(item), icon: const Icon(Icons.edit_outlined)),
                  IconButton(onPressed: () => _delete(item), icon: const Icon(Icons.delete_outline)),
                ]),
                children: [
                  if (fields.isEmpty) const ListTile(title: Text('Sin campos configurables todavía.')),
                  ...fields.map((field) => ListTile(
                    dense: true,
                    leading: const Icon(Icons.input),
                    title: Text(field.label),
                    subtitle: Text('${field.type}${field.required ? ' · obligatorio' : ''}${field.confidential ? ' · confidencial' : ''}'),
                    trailing: Wrap(children: [
                      IconButton(onPressed: () => _editField(item.id, field), icon: const Icon(Icons.edit_outlined)),
                      IconButton(onPressed: () => _deleteField(field), icon: const Icon(Icons.delete_outline)),
                    ]),
                  )),
                  ListTile(leading: const Icon(Icons.add), title: const Text('Añadir campo'), onTap: () => _editField(item.id)),
                ],
              ),
            );
          }),
          FilledButton.icon(onPressed: () => _edit(), icon: const Icon(Icons.add), label: const Text('Añadir tipo de sesión')),
        ],
      ),
    );
  }
}
