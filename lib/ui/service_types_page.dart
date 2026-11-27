import 'package:flutter/material.dart';

import '../db/encrypted_database.dart';
import '../db/orientation_repository.dart';

class ServiceTypesPage extends StatefulWidget {
  const ServiceTypesPage({required this.database, super.key});
  final EncryptedDatabase database;
  @override State<ServiceTypesPage> createState() => _ServiceTypesPageState();
}
class _ServiceTypesPageState extends State<ServiceTypesPage> {
  late final _repo = OrientationRepository(widget.database);
  Future<void> _add() async {
    final name = TextEditingController(); final duration = TextEditingController(text: '60');
    final ok = await showDialog<bool>(context: context, builder: (context) => AlertDialog(title: const Text('Nuevo tipo de sesión'), content: Column(mainAxisSize: MainAxisSize.min, children: [const Text('Sirve para definir plantillas de entrevista, duración, confidencialidad y recordatorios reutilizables.'), const SizedBox(height: 12), TextField(controller: name, decoration: const InputDecoration(labelText: 'Nombre')), TextField(controller: duration, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Duración en minutos'))]), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Guardar'))])) ?? false;
    if (ok && name.text.trim().isNotEmpty) { _repo.createServiceType(name: name.text, durationMinutes: int.tryParse(duration.text) ?? 60); setState(() {}); }
    name.dispose(); duration.dispose();
  }
  @override Widget build(BuildContext context) { final items = _repo.serviceTypes(); return Scaffold(appBar: AppBar(title: const Text('Tipos de sesión'), leading: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back)), actions: [IconButton(onPressed: _add, icon: const Icon(Icons.add))]), body: ListView(padding: const EdgeInsets.all(20), children: [Card(child: const Padding(padding: EdgeInsets.all(16), child: Text('Los tipos de sesión son plantillas internas: entrevista inicial, seguimiento, reunión familiar o valoración. Permiten reutilizar duración, confidencialidad y recordatorios.'))), const SizedBox(height: 12), ...items.map((item) => Card(child: ListTile(leading: const Icon(Icons.tune), title: Text(item.name), subtitle: Text('${item.durationMinutes} min · ${item.confidential ? 'Confidencial' : 'Normal'}')))), FilledButton.icon(onPressed: _add, icon: const Icon(Icons.add), label: const Text('Añadir tipo de sesión'))])); }
}
