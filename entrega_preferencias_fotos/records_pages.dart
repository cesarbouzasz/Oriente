import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

import '../db/encrypted_database.dart';
import '../db/orientation_repository.dart';
import '../models/orientation_models.dart';

class RecordsPage extends StatefulWidget {
  const RecordsPage({required this.database, super.key});
  final EncryptedDatabase database;
  @override
  State<RecordsPage> createState() => _RecordsPageState();
}

class _RecordsPageState extends State<RecordsPage> {
  late final _repo = OrientationRepository(widget.database);

  Future<String> _pickPhoto() async {
    final result = await FilePicker.pickFiles(type: FileType.image);
    return result?.files.single.path ?? '';
  }

  Future<void> _addCenter() async {
    final name = TextEditingController(); final address = TextEditingController(); String photoPath = '';
    final ok = await showDialog<bool>(context: context, builder: (context) => StatefulBuilder(builder: (context, dialogSetState) => AlertDialog(title: const Text('Añadir centro'), content: Column(mainAxisSize: MainAxisSize.min, children: [TextField(controller: name, decoration: const InputDecoration(labelText: 'Nombre del centro')), TextField(controller: address, decoration: const InputDecoration(labelText: 'Dirección')), const SizedBox(height: 8), OutlinedButton.icon(onPressed: () async { final path = await _pickPhoto(); if (path.isNotEmpty) dialogSetState(() => photoPath = path); }, icon: const Icon(Icons.add_photo_alternate_outlined), label: Text(photoPath.isEmpty ? 'Subir logo o foto' : 'Foto seleccionada'))]), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Guardar'))]))) ?? false;
    if (ok && name.text.trim().isNotEmpty) { _repo.createCenter(name: name.text, address: address.text, photoPath: photoPath); setState(() {}); }
    name.dispose(); address.dispose();
  }

  Future<void> _addStudent() async {
    final centers = _repo.centers();
    if (centers.isEmpty) { await _addCenter(); if (!mounted || _repo.centers().isEmpty) return; }
    final groups = _repo.groups(centerId: _repo.centers().first['id'] as String);
    final groupId = groups.isEmpty ? _repo.createGroup(centerId: _repo.centers().first['id'] as String, name: 'General') : groups.first['id'] as String;
    final name = TextEditingController(); final course = TextEditingController(); final notes = TextEditingController(); String photoPath = '';
    final ok = await showDialog<bool>(context: context, builder: (context) => StatefulBuilder(builder: (context, dialogSetState) => AlertDialog(title: const Text('Nueva ficha de alumno'), content: SingleChildScrollView(child: Column(children: [TextField(controller: name, decoration: const InputDecoration(labelText: 'Nombre completo')), TextField(controller: course, decoration: const InputDecoration(labelText: 'Curso / etapa')), TextField(controller: notes, maxLines: 3, decoration: const InputDecoration(labelText: 'Notas confidenciales')), const SizedBox(height: 8), OutlinedButton.icon(onPressed: () async { final path = await _pickPhoto(); if (path.isNotEmpty) dialogSetState(() => photoPath = path); }, icon: const Icon(Icons.add_photo_alternate_outlined), label: Text(photoPath.isEmpty ? 'Subir foto de perfil' : 'Foto seleccionada'))])), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Crear ficha'))]))) ?? false;
    if (ok && name.text.trim().isNotEmpty) { _repo.createStudent(name: name.text, groupId: groupId, course: course.text, notes: notes.text, photoPath: photoPath); setState(() {}); }
    name.dispose(); course.dispose(); notes.dispose();
  }

  Future<void> _addProfessional() async {
    final centers = _repo.centers();
    if (centers.isEmpty) { await _addCenter(); if (!mounted || _repo.centers().isEmpty) return; }
    final name = TextEditingController(); final role = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (context) => AlertDialog(title: const Text('Nuevo profesional'), content: Column(mainAxisSize: MainAxisSize.min, children: [TextField(controller: name, decoration: const InputDecoration(labelText: 'Nombre')), TextField(controller: role, decoration: const InputDecoration(labelText: 'Cargo'))]), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Guardar'))])) ?? false;
    if (ok && name.text.trim().isNotEmpty) { _repo.createProfessional(name: name.text, centerId: _repo.centers().first['id'] as String, role: role.text); setState(() {}); }
    name.dispose(); role.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final students = _repo.students(); final professionals = _repo.professionals(); final centers = _repo.centers();
    return Scaffold(appBar: AppBar(title: const Text('Fichas y personas'), leading: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back))), body: ListView(padding: const EdgeInsets.all(20), children: [Row(children: [Expanded(child: Text('Centros y fichas', style: Theme.of(context).textTheme.headlineSmall)), OutlinedButton.icon(onPressed: _addCenter, icon: const Icon(Icons.add_business), label: const Text('Centro'))]), const SizedBox(height: 8), ...centers.map((c) => ListTile(leading: _photoAvatar(c['photo_path'] as String?, Icons.school), title: Text(c['name'] as String), subtitle: Text(c['address'] as String))), const Divider(), Wrap(spacing: 8, children: [FilledButton.icon(onPressed: _addStudent, icon: const Icon(Icons.person_add), label: const Text('Nueva ficha alumno')), OutlinedButton.icon(onPressed: _addProfessional, icon: const Icon(Icons.badge), label: const Text('Nuevo profesional'))]), const SizedBox(height: 16), Text('Alumnos', style: Theme.of(context).textTheme.titleLarge), if (students.isEmpty) const ListTile(title: Text('Todavía no hay fichas. Pulsa “Nueva ficha alumno”.')), ...students.map((item) => Card(child: ListTile(leading: _photoAvatar(item.photoPath, Icons.person), title: Text(item.name), subtitle: Text('${item.course}\n${item.notes}'), isThreeLine: item.notes.isNotEmpty, trailing: _AttentionDot(level: item.attentionLevel)))), const Divider(), Text('Profesionales', style: Theme.of(context).textTheme.titleLarge), if (professionals.isEmpty) const ListTile(title: Text('Todavía no hay profesionales registrados.')), ...professionals.map((item) => ListTile(leading: const Icon(Icons.badge), title: Text(item.name), subtitle: Text(item.role))) ]));
  }

  Widget _photoAvatar(String? path, IconData fallback) => path != null && path.isNotEmpty && File(path).existsSync() ? CircleAvatar(backgroundImage: FileImage(File(path))) : CircleAvatar(child: Icon(fallback));
}

class _AttentionDot extends StatelessWidget { const _AttentionDot({required this.level}); final int level; @override Widget build(BuildContext context) => Container(width: 14, height: 14, decoration: BoxDecoration(shape: BoxShape.circle, color: [Colors.green, Colors.amber, Colors.red][level.clamp(0, 2)])); }
