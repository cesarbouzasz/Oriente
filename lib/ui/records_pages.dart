import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

import '../db/encrypted_database.dart';
import '../db/orientation_repository.dart';
import '../models/orientation_models.dart';

class RecordsPage extends StatefulWidget {
  const RecordsPage({required this.database, super.key});
  final EncryptedDatabase database;
  @override State<RecordsPage> createState() => _RecordsPageState();
}

class _RecordsPageState extends State<RecordsPage> {
  late final _repo = OrientationRepository(widget.database);

  Future<String> _pickPhoto() async {
    final result = await FilePicker.pickFiles(type: FileType.image);
    return result?.single.path ?? '';
  }

  Future<void> _addCenter() async {
    final name = TextEditingController();
    final address = TextEditingController();
    final code = TextEditingController();
    final contact = TextEditingController();
    final director = TextEditingController();
    final services = TextEditingController();
    String photoPath = '';
    final ok = await showDialog<bool>(context: context, builder: (context) => StatefulBuilder(builder: (context, setDialog) => AlertDialog(
      title: const Text('Ficha completa de centro'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Nombre oficial del centro *')),
        TextField(controller: code, decoration: const InputDecoration(labelText: 'Código / CIF / identificador')),
        TextField(controller: address, decoration: const InputDecoration(labelText: 'Dirección y localidad')),
        TextField(controller: contact, decoration: const InputDecoration(labelText: 'Teléfono y correo de contacto')),
        TextField(controller: director, decoration: const InputDecoration(labelText: 'Dirección del centro / persona de referencia')),
        TextField(controller: services, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Servicios, recursos y observaciones', alignLabelWithHint: true)),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: () async { final path = await _pickPhoto(); if (path.isNotEmpty) setDialog(() => photoPath = path); }, icon: const Icon(Icons.add_photo_alternate_outlined), label: Text(photoPath.isEmpty ? 'Subir logo o foto' : 'Foto seleccionada')),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Guardar ficha'))],
    ))) ?? false;
    if (ok && name.text.trim().isNotEmpty) {
      final extra = ['Código: ${code.text}', 'Contacto: ${contact.text}', 'Dirección del centro: ${director.text}', 'Servicios y observaciones: ${services.text}'].where((value) => !value.endsWith(': ')).join('\n');
      _repo.createCenter(name: name.text, address: '${address.text}\n$extra'.trim(), photoPath: photoPath);
      if (mounted) setState(() {});
    }
    for (final controller in [name, address, code, contact, director, services]) { controller.dispose(); }
  }

  Future<void> _addStudent() async {
    if (_repo.centers().isEmpty) { await _addCenter(); if (!mounted || _repo.centers().isEmpty) return; }
    final centerId = _repo.centers().first['id'] as String;
    final groups = _repo.groups(centerId: centerId);
    final groupId = groups.isEmpty ? _repo.createGroup(centerId: centerId, name: 'General') : groups.first['id'] as String;
    final name = TextEditingController(); final birth = TextEditingController(); final course = TextEditingController(); final guardians = TextEditingController(); final contact = TextEditingController(); final needs = TextEditingController(); final strengths = TextEditingController(); final measures = TextEditingController(); final notes = TextEditingController();
    String photoPath = '';
    final ok = await showDialog<bool>(context: context, builder: (context) => StatefulBuilder(builder: (context, setDialog) => AlertDialog(
      title: const Text('Ficha completa de alumno o alumna'),
      content: SingleChildScrollView(child: Column(children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Nombre y apellidos *')),
        TextField(controller: birth, decoration: const InputDecoration(labelText: 'Fecha de nacimiento')),
        TextField(controller: course, decoration: const InputDecoration(labelText: 'Curso, etapa y grupo')),
        TextField(controller: guardians, decoration: const InputDecoration(labelText: 'Tutores legales y relación')),
        TextField(controller: contact, decoration: const InputDecoration(labelText: 'Teléfono, correo y contacto preferente')),
        TextField(controller: needs, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Necesidades específicas, diagnóstico o motivo de atención', alignLabelWithHint: true)),
        TextField(controller: strengths, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Fortalezas, intereses y apoyos que funcionan', alignLabelWithHint: true)),
        TextField(controller: measures, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Adaptaciones, medidas y seguimiento', alignLabelWithHint: true)),
        TextField(controller: notes, minLines: 3, maxLines: 6, decoration: const InputDecoration(labelText: 'Notas confidenciales del orientador', alignLabelWithHint: true)),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: () async { final path = await _pickPhoto(); if (path.isNotEmpty) setDialog(() => photoPath = path); }, icon: const Icon(Icons.add_photo_alternate_outlined), label: Text(photoPath.isEmpty ? 'Subir foto de perfil' : 'Foto seleccionada')),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Crear ficha'))],
    ))) ?? false;
    if (ok && name.text.trim().isNotEmpty) {
      final profile = ['Fecha de nacimiento: ${birth.text}', 'Tutores legales: ${guardians.text}', 'Contacto: ${contact.text}', 'Necesidades y motivo: ${needs.text}', 'Fortalezas: ${strengths.text}', 'Adaptaciones y seguimiento: ${measures.text}', 'Notas del orientador: ${notes.text}'].where((value) => !value.endsWith(': ')).join('\n');
      _repo.createStudent(name: name.text, groupId: groupId, course: course.text, notes: profile, photoPath: photoPath);
      if (mounted) setState(() {});
    }
    for (final controller in [name, birth, course, guardians, contact, needs, strengths, measures, notes]) { controller.dispose(); }
  }

  Future<void> _addProfessional() async {
    if (_repo.centers().isEmpty) { await _addCenter(); if (!mounted || _repo.centers().isEmpty) return; }
    final name = TextEditingController(); final role = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (context) => AlertDialog(title: const Text('Ficha de profesional'), content: Column(mainAxisSize: MainAxisSize.min, children: [TextField(controller: name, decoration: const InputDecoration(labelText: 'Nombre')), TextField(controller: role, decoration: const InputDecoration(labelText: 'Cargo, especialidad y contacto'))]), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Guardar'))])) ?? false;
    if (ok && name.text.trim().isNotEmpty) { _repo.createProfessional(name: name.text, centerId: _repo.centers().first['id'] as String, role: role.text); setState(() {}); }
    name.dispose(); role.dispose();
  }

  Widget _photoAvatar(String? path, IconData fallback) => path != null && path.isNotEmpty && File(path).existsSync() ? CircleAvatar(backgroundImage: FileImage(File(path))) : CircleAvatar(child: Icon(fallback));

  Future<void> _showDocument(Map<String, Object?> doc) => showDialog<void>(context: context, builder: (context) => AlertDialog(title: Text(doc['title'] as String), content: Text('Documento vinculado a esta ficha.\nTipo: ${doc['document_type']}\nEstado: ${doc['status']}\nVersión: ${doc['version']}\nRuta: ${doc['file_path'] ?? 'pendiente de exportación'}'), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar'))]));

  Widget _studentTile(Student item) {
    final docs = _repo.documentVersions(item.id);
    return Card(child: ExpansionTile(
      leading: _photoAvatar(item.photoPath, Icons.person),
      title: Text(item.name),
      subtitle: Text('${item.course}\n${item.notes}', maxLines: 4, overflow: TextOverflow.ellipsis),
      children: [
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Align(alignment: Alignment.centerLeft, child: Text('Informes y documentos vinculados', style: Theme.of(context).textTheme.titleMedium))),
        if (docs.isEmpty) const ListTile(dense: true, title: Text('No hay informes vinculados todavía.')),
        ...docs.map((doc) => ListTile(dense: true, leading: const Icon(Icons.link), title: Text(doc['title'] as String), subtitle: Text('${doc['document_type']} · ${doc['status']} · v${doc['version']}'), onTap: () => _showDocument(doc))),
      ],
    ));
  }

  @override
  Widget build(BuildContext context) {
    final students = _repo.students(); final professionals = _repo.professionals(); final centers = _repo.centers();
    return Scaffold(appBar: AppBar(title: const Text('Fichas y personas'), leading: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back))), body: ListView(padding: const EdgeInsets.all(20), children: [
      Row(children: [Expanded(child: Text('Centros y fichas', style: Theme.of(context).textTheme.headlineSmall)), OutlinedButton.icon(onPressed: _addCenter, icon: const Icon(Icons.add_business), label: const Text('Centro'))]),
      const SizedBox(height: 8),
      ...centers.map((c) => ListTile(leading: _photoAvatar(c['photo_path'] as String?, Icons.school), title: Text(c['name'] as String), subtitle: Text(c['address'] as String))),
      const Divider(),
      Wrap(spacing: 8, children: [FilledButton.icon(onPressed: _addStudent, icon: const Icon(Icons.person_add), label: const Text('Nueva ficha alumno')), OutlinedButton.icon(onPressed: _addProfessional, icon: const Icon(Icons.badge), label: const Text('Nuevo profesional'))]),
      const SizedBox(height: 16), Text('Alumnos', style: Theme.of(context).textTheme.titleLarge),
      if (students.isEmpty) const ListTile(title: Text('Todavía no hay fichas. Pulsa “Nueva ficha alumno”.')),
      ...students.map(_studentTile),
      const Divider(), Text('Profesionales', style: Theme.of(context).textTheme.titleLarge),
      if (professionals.isEmpty) const ListTile(title: Text('Todavía no hay profesionales registrados.')),
      ...professionals.map((item) => ListTile(leading: const Icon(Icons.badge), title: Text(item.name), subtitle: Text(item.role))),
    ]));
  }
}

class _AttentionDot extends StatelessWidget { const _AttentionDot({required this.level}); final int level; @override Widget build(BuildContext context) => Container(width: 14, height: 14, decoration: BoxDecoration(shape: BoxShape.circle, color: [Colors.green, Colors.amber, Colors.red][level.clamp(0, 2)])); }
