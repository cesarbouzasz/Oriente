import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:crypto/crypto.dart';

import '../db/encrypted_database.dart';
import '../db/orientation_repository.dart';
import '../models/orientation_models.dart';
import '../services/document_import_service.dart';
import '../services/document_export_service.dart';
import '../services/portable_storage_service.dart';
import 'student_case_page.dart';

class RecordsPage extends StatefulWidget {
  const RecordsPage({required this.database, super.key});
  final EncryptedDatabase database;
  @override State<RecordsPage> createState() => _RecordsPageState();
}

class _RecordsPageState extends State<RecordsPage> {
  late final _repo = OrientationRepository(widget.database);
  final _importer = DocumentImportService();
  final _exporter = DocumentExportService();
  final _storage = PortableStorageService();
  String _query = '';
  String? _centerFilter;
  String? _groupFilter;
  int? _attentionFilter;

  Future<String> _pickPhoto() async {
    final result = await FilePicker.pickFiles(type: FileType.image);
    final sourcePath = result?.single.path;
    if (sourcePath == null || sourcePath.isEmpty) return '';
    final stored = await _storage.copyInto(sourcePath, 'fotos');
    return _storage.relativePath(stored.path);
  }

  Future<bool> _previewSpreadsheet(List<List<String>> rows, String fileName) async {
    if (!mounted) return false;
    if (rows.isEmpty) {
      return await showDialog<bool>(context: context, builder: (context) => AlertDialog(title: Text('Vista previa · $fileName'), content: const Text('No se han encontrado filas legibles.'), actions: [FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Continuar'))])) ?? false;
    }
    var columns = 0;
    for (final row in rows.take(50)) { if (row.length > columns) columns = row.length; }
    final visibleRows = rows.take(50).toList();
    final accepted = await showDialog<bool>(context: context, builder: (context) => AlertDialog(title: Text('Vista previa · $fileName'), content: SizedBox(width: 850, height: 480, child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: SingleChildScrollView(child: DataTable(columns: List.generate(columns, (index) => DataColumn(label: Text('Columna ${index + 1}'))), rows: visibleRows.map((row) => DataRow(cells: List.generate(columns, (index) => DataCell(Text(index < row.length ? row[index] : ''))))).toList())))), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Continuar con la revisión'))])) ?? false;
    return accepted;
  }

  Future<String?> _mapSpreadsheet(List<List<String>> rows) async {
    if (rows.length < 2 || rows.first.isEmpty) return null;
    final headers = rows.first;
    final values = rows[1];
    final labels = <String, String>{'name': 'Nombre y apellidos', 'birthDate': 'Fecha de nacimiento', 'course': 'Curso / grupo', 'guardians': 'Tutores legales', 'needs': 'Necesidades o motivo de atención', 'notes': 'Observaciones'};
    final selected = <String, int?>{for (final key in labels.keys) key: null};
    final accepted = await showDialog<bool>(context: context, builder: (context) => StatefulBuilder(builder: (context, setDialog) => AlertDialog(title: const Text('Mapear columnas'), content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: labels.entries.map((entry) => DropdownButtonFormField<int>(value: selected[entry.key] ?? -1, decoration: InputDecoration(labelText: entry.value), items: [const DropdownMenuItem(value: -1, child: Text('Sin asignar')), ...List.generate(headers.length, (index) => DropdownMenuItem(value: index, child: Text(headers[index].isEmpty ? 'Columna ${index + 1}' : headers[index])))], onChanged: (value) => setDialog(() => selected[entry.key] = value == null || value < 0 ? null : value))).toList())), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Usar detección automática')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Aplicar mapeo'))]))) ?? false;
    if (!accepted) return null;
    return labels.keys.where((key) => selected[key] != null && selected[key]! < values.length).map((key) => '${labels[key]}: ${values[selected[key]!] }').join('\n');
  }

  Future<void> _importDocument() async {
    final students = _repo.students();
    if (students.isEmpty) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Crea primero una ficha de alumno.'))); return; }
    final selected = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['docx', 'odt', 'xlsx', 'ods', 'pdf', 'txt', 'md', 'csv']);
    if (selected == null || selected.isEmpty || !mounted) return;
      final file = selected.single;
      final path = file.path;
      if (path == null) return;
      final storedDocument = await _storage.copyInto(path, 'documentos');
      try {
      final documentBytes = Uint8List.fromList(await storedDocument.readAsBytes());
      final extension = file.name.split('.').last.toLowerCase();
      final spreadsheet = extension == 'xlsx' || extension == 'ods' || extension == 'csv';
      final rows = spreadsheet ? await _importer.spreadsheetRows(documentBytes, file.name) : const <List<String>>[];
      if (spreadsheet && !await _previewSpreadsheet(rows, file.name)) return;
      final mapped = spreadsheet ? await _mapSpreadsheet(rows) : null;
      final draft = extension == 'pdf' || mapped == null || mapped.trim().isEmpty ? await _importer.extract(documentBytes, file.name) : _importer.reviewText(mapped, extension);
      if (!mounted) return;
      String studentId = students.first.id;
      final accepted = await showDialog<bool>(context: context, builder: (context) => StatefulBuilder(builder: (context, setDialog) => AlertDialog(title: const Text('Revisión de importación'), content: SizedBox(width: 560, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [DropdownButtonFormField<String>(value: studentId, decoration: const InputDecoration(labelText: 'Ficha que se cubrirá'), items: students.map((item) => DropdownMenuItem(value: item.id, child: Text('${item.name} · ${item.id.substring(0, 8)}'))).toList(), onChanged: (value) { if (value != null) setDialog(() => studentId = value); }), Text('Formato: ${draft.sourceFormat}. Los datos detectados son propuestas y deben comprobarse antes de guardar.', style: Theme.of(context).textTheme.bodySmall), if (draft.sourceFormat == 'pdf') const ListTile(leading: Icon(Icons.picture_as_pdf, color: Colors.orange), title: Text('Texto PDF extraído para revisión'), subtitle: Text('Los PDF escaneados sin capa de texto no generan propuestas automáticamente.')), ...draft.fields.map((field) => ListTile(dense: true, leading: Icon(field.confidence >= .75 ? Icons.check_circle : Icons.help_outline, color: field.confidence >= .75 ? Colors.green : Colors.orange), title: Text(field.label), subtitle: Text('${field.value}\nConfianza: ${(field.confidence * 100).round()}% · ${field.origin}')))]))), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Guardar revisado'))]))) ?? false;
      if (!accepted || !mounted) return;
      final current = students.firstWhere((item) => item.id == studentId);
      TemplateFieldProposal field(String key) => draft.fields.firstWhere((item) => item.key == key);
      final importedNotes = draft.fields.where((field) => field.accepted && field.value.trim().isNotEmpty).map((field) => '${field.label}: ${field.value}').join('\n');
      final importedName = field('name');
      final importedBirth = field('birthDate');
      final importedCourse = field('course');
      _repo.updateStudent(Student(id: current.id, name: importedName.confidence >= .75 ? importedName.value : current.name, groupId: current.groupId, birthDate: importedBirth.confidence >= .75 ? importedBirth.value : current.birthDate, course: importedCourse.confidence >= .75 ? importedCourse.value : current.course, notes: '${current.notes}\n$importedNotes'.trim(), attentionLevel: current.attentionLevel, photoPath: current.photoPath));
      _repo.createDocumentVersion(studentId: current.id, type: draft.sourceFormat, title: file.name, path: await _storage.relativePath(storedDocument.path), sha256: sha256.convert(documentBytes).toString());
      setState(() {});
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Datos importados y guardados tras revisión.')));
    } on UnsupportedError catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message ?? 'Formato no compatible.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo leer el documento: $error')));
    }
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

  Future<void> _editCenter(Map<String, Object?> center) async {
    final name = TextEditingController(text: center['name'] as String? ?? '');
    final address = TextEditingController(text: center['address'] as String? ?? '');
    final ok = await showDialog<bool>(context: context, builder: (context) => AlertDialog(title: const Text('Editar centro'), content: Column(mainAxisSize: MainAxisSize.min, children: [TextField(controller: name, decoration: const InputDecoration(labelText: 'Nombre')), TextField(controller: address, maxLines: 4, decoration: const InputDecoration(labelText: 'Datos del centro'))]), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Guardar'))])) ?? false;
    if (ok && name.text.trim().isNotEmpty) { _repo.updateCenter(id: center['id'] as String, name: name.text, address: address.text); if (mounted) setState(() {}); }
    name.dispose(); address.dispose();
  }

  Future<void> _deleteCenter(Map<String, Object?> center) async {
    final ok = await showDialog<bool>(context: context, builder: (context) => AlertDialog(title: const Text('Eliminar centro'), content: Text('¿Eliminar el centro “${center['name']}” y sus grupos asociados?'), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Eliminar'))])) ?? false;
    if (ok) { _repo.deleteCenter(center['id'] as String); if (mounted) setState(() {}); }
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
    final centers = _repo.centers();
    var centerId = centers.first['id'] as String;
    final name = TextEditingController(); final role = TextEditingController(); final notes = TextEditingController();
    var attention = 0;
    final ok = await showDialog<bool>(context: context, builder: (context) => StatefulBuilder(builder: (context, setDialog) => AlertDialog(title: const Text('Ficha de profesional'), content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [DropdownButtonFormField<String>(value: centerId, decoration: const InputDecoration(labelText: 'Centro asociado'), items: centers.map((center) => DropdownMenuItem(value: center['id'] as String, child: Text(center['name'] as String))).toList(), onChanged: (value) { if (value != null) setDialog(() => centerId = value); }), TextField(controller: name, decoration: const InputDecoration(labelText: 'Nombre y apellidos *')), TextField(controller: role, decoration: const InputDecoration(labelText: 'Cargo, especialidad y contacto')), TextField(controller: notes, minLines: 3, maxLines: 6, decoration: const InputDecoration(labelText: 'Notas, disponibilidad y seguimiento', alignLabelWithHint: true)), DropdownButtonFormField<int>(value: attention, decoration: const InputDecoration(labelText: 'Nivel de atención'), items: const [DropdownMenuItem(value: 0, child: Text('Verde · ordinario')), DropdownMenuItem(value: 1, child: Text('Ámbar · atención')), DropdownMenuItem(value: 2, child: Text('Rojo · prioridad'))], onChanged: (value) { if (value != null) setDialog(() => attention = value); })])), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Guardar'))]))) ?? false;
    if (ok && name.text.trim().isNotEmpty) { _repo.createProfessional(name: name.text, centerId: centerId, role: role.text, notes: notes.text, attentionLevel: attention); if (mounted) setState(() {}); }
    name.dispose(); role.dispose(); notes.dispose();
  }

  Future<void> _editProfessional(Professional item) async {
    final centers = _repo.centers();
    var centerId = centers.any((center) => center['id'] == item.centerId) ? item.centerId : centers.first['id'] as String;
    final name = TextEditingController(text: item.name);
    final role = TextEditingController(text: item.role);
    final notes = TextEditingController(text: item.notes);
    var attention = item.attentionLevel;
    final ok = await showDialog<bool>(context: context, builder: (context) => StatefulBuilder(builder: (context, setDialog) => AlertDialog(title: const Text('Editar ficha de profesional'), content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [DropdownButtonFormField<String>(value: centerId, decoration: const InputDecoration(labelText: 'Centro asociado'), items: centers.map((center) => DropdownMenuItem(value: center['id'] as String, child: Text(center['name'] as String))).toList(), onChanged: (value) { if (value != null) setDialog(() => centerId = value); }), TextField(controller: name, decoration: const InputDecoration(labelText: 'Nombre')), TextField(controller: role, decoration: const InputDecoration(labelText: 'Cargo, especialidad y contacto')), TextField(controller: notes, minLines: 3, maxLines: 6, decoration: const InputDecoration(labelText: 'Notas y seguimiento', alignLabelWithHint: true)), DropdownButtonFormField<int>(value: attention, decoration: const InputDecoration(labelText: 'Nivel de atención'), items: const [DropdownMenuItem(value: 0, child: Text('Verde · ordinario')), DropdownMenuItem(value: 1, child: Text('Ámbar · atención')), DropdownMenuItem(value: 2, child: Text('Rojo · prioridad'))], onChanged: (value) { if (value != null) setDialog(() => attention = value); })])), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Guardar'))]))) ?? false;
    if (ok && name.text.trim().isNotEmpty) { _repo.updateProfessional(Professional(id: item.id, name: name.text, centerId: centerId, role: role.text, notes: notes.text, attentionLevel: attention)); if (mounted) setState(() {}); }
    name.dispose(); role.dispose(); notes.dispose();
  }

  Future<void> _deleteProfessional(Professional item) async {
    final ok = await showDialog<bool>(context: context, builder: (context) => AlertDialog(title: const Text('Eliminar profesional'), content: Text('¿Eliminar la ficha de “${item.name}”?'), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Eliminar'))])) ?? false;
    if (ok) { _repo.deleteProfessional(item.id); if (mounted) setState(() {}); }
  }

  Widget _photoAvatar(String? path, IconData fallback) {
    if (path == null || path.isEmpty) return CircleAvatar(child: Icon(fallback));
    return FutureBuilder<File>(future: _storage.resolve(path), builder: (context, snapshot) {
      final file = snapshot.data;
      if (file != null && file.existsSync()) return CircleAvatar(backgroundImage: FileImage(file));
      return CircleAvatar(child: Icon(fallback));
    });
  }

  Future<void> _showDocument(Map<String, Object?> doc) async {
    final title = doc['title'] as String? ?? 'Documento';
    final storedPath = doc['file_path'] as String? ?? '';
    final extension = title.split('.').last.toLowerCase();
    if (storedPath.isNotEmpty && (extension == 'xlsx' || extension == 'ods' || extension == 'csv')) {
      final file = await _storage.resolve(storedPath);
      if (await file.exists()) {
        final rows = await _importer.spreadsheetRows(Uint8List.fromList(await file.readAsBytes()), title);
        await _previewSpreadsheet(rows, title);
        return;
      }
    }
    if (!mounted) return;
    final status = doc['status'] as String? ?? 'draft';
    final actions = <Widget>[TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar'))];
    final next = {'draft': 'in_review', 'in_review': 'validated', 'validated': 'final', 'final': 'archived'}[status];
    if (next != null) actions.insert(0, FilledButton(onPressed: () async { Navigator.pop(context); await _transitionDocument(doc, next); }, child: Text(_documentStatusLabel(next))));
    await showDialog<void>(context: context, builder: (context) => AlertDialog(title: Text(title), content: Text('Documento vinculado a esta ficha.\nTipo: ${doc['document_type']}\nEstado: ${_documentStatusLabel(status)}\nVersión: ${doc['version']}\nRuta: ${storedPath.isEmpty ? 'pendiente de exportación' : storedPath}'), actions: actions));
  }

  Future<void> _transitionDocument(Map<String, Object?> doc, String status) async {
    try {
      _repo.transitionDocumentStatus(id: doc['id'] as String, status: status, reviewedBy: 'Orientador local');
      if (mounted) { setState(() {}); ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Documento actualizado a ${_documentStatusLabel(status)}.'))); }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo cambiar el estado: $error')));
    }
  }

  String _documentStatusLabel(String status) => {'draft': 'Borrador', 'in_review': 'En revisión', 'validated': 'Validado', 'final': 'Final', 'signed': 'Firmado', 'archived': 'Archivado'}[status] ?? status;

  Future<void> _editStudent(Student item) async {
    final name = TextEditingController(text: item.name);
    final course = TextEditingController(text: item.course);
    final notes = TextEditingController(text: item.notes);
    final ok = await showDialog<bool>(context: context, builder: (context) => AlertDialog(title: const Text('Editar ficha de alumno'), content: SingleChildScrollView(child: Column(children: [TextField(controller: name, decoration: const InputDecoration(labelText: 'Nombre')), TextField(controller: course, decoration: const InputDecoration(labelText: 'Curso / grupo')), TextField(controller: notes, minLines: 6, maxLines: 12, decoration: const InputDecoration(labelText: 'Campos y observaciones del orientador', alignLabelWithHint: true))])), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Guardar'))])) ?? false;
    if (ok && name.text.trim().isNotEmpty) { _repo.updateStudent(Student(id: item.id, name: name.text, groupId: item.groupId, birthDate: item.birthDate, course: course.text, notes: notes.text, attentionLevel: item.attentionLevel, photoPath: item.photoPath)); if (mounted) setState(() {}); }
    name.dispose(); course.dispose(); notes.dispose();
  }

  Future<void> _deleteStudent(Student item) async {
    final ok = await showDialog<bool>(context: context, builder: (context) => AlertDialog(title: const Text('Eliminar ficha'), content: Text('¿Eliminar “${item.name}” y sus documentos vinculados?'), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Eliminar'))])) ?? false;
    if (ok) { _repo.deleteStudent(item.id); if (mounted) setState(() {}); }
  }

  Future<void> _exportStudent(Student item, String format) async {
    if (format == 'docx') await _exporter.exportStudentDocx(item);
    if (format == 'odt') await _exporter.exportStudentOdt(item);
    if (format == 'xlsx') await _exporter.exportStudentXlsx(item);
    if (format == 'ods') await _exporter.exportStudentOds(item);
    if (format == 'csv') await _exporter.exportStudentCsv(item);
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ficha exportada en $format.')));
  }

  void _openStudentCase(Student item) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => StudentCasePage(database: widget.database, student: item)));
  }

  Widget _studentTile(Student item) {
    final docs = _repo.documentVersions(item.id);
    return Card(child: ExpansionTile(
      leading: Row(mainAxisSize: MainAxisSize.min, children: [_AttentionDot(level: item.attentionLevel), const SizedBox(width: 6), _photoAvatar(item.photoPath, Icons.person)]),
      trailing: Wrap(spacing: 0, children: [IconButton(onPressed: () => _openStudentCase(item), icon: const Icon(Icons.timeline_outlined), tooltip: 'Historial completo del caso'), IconButton(onPressed: () => _editStudent(item), icon: const Icon(Icons.edit_outlined), tooltip: 'Editar'), PopupMenuButton<String>(onSelected: (value) => _exportStudent(item, value), itemBuilder: (context) => const [PopupMenuItem(value: 'docx', child: Text('Exportar DOCX')), PopupMenuItem(value: 'odt', child: Text('Exportar ODT')), PopupMenuItem(value: 'xlsx', child: Text('Exportar XLSX')), PopupMenuItem(value: 'ods', child: Text('Exportar ODS')), PopupMenuItem(value: 'csv', child: Text('Exportar CSV'))]), IconButton(onPressed: () => _deleteStudent(item), icon: const Icon(Icons.delete_outline), tooltip: 'Eliminar')]),
      title: Text(item.name),
      subtitle: Text('ID persona: ${item.id}\n${item.course}\n${item.notes}', maxLines: 5, overflow: TextOverflow.ellipsis),
      children: [
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Align(alignment: Alignment.centerLeft, child: Text('Informes y documentos vinculados', style: Theme.of(context).textTheme.titleMedium))),
        if (docs.isEmpty) const ListTile(dense: true, title: Text('No hay informes vinculados todavía.')),
        ...docs.map((doc) => ListTile(dense: true, leading: const Icon(Icons.link), title: Text(doc['title'] as String), subtitle: Text('${doc['document_type']} · ${_documentStatusLabel(doc['status'] as String? ?? 'draft')} · v${doc['version']}'), onTap: () => _showDocument(doc))),
      ],
    ));
  }

  Widget _filters(List<Map<String, Object?>> centers) {
    final groups = _repo.groups(centerId: _centerFilter);
    if (_groupFilter != null && !groups.any((group) => group['id'] == _groupFilter)) _groupFilter = null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Wrap(spacing: 18, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          DropdownButton<String>(value: _centerFilter, hint: const Text('Todos los centros'), underline: const SizedBox(), items: centers.map((center) => DropdownMenuItem(value: center['id'] as String, child: Text(center['name'] as String))).toList(), onChanged: (value) => setState(() { _centerFilter = value; _groupFilter = null; })),
          DropdownButton<String>(value: _groupFilter, hint: const Text('Todos los grupos'), underline: const SizedBox(), items: groups.map((group) => DropdownMenuItem(value: group['id'] as String, child: Text(group['name'] as String))).toList(), onChanged: (value) => setState(() => _groupFilter = value)),
          DropdownButton<int>(value: _attentionFilter ?? -1, underline: const SizedBox(), items: const [DropdownMenuItem(value: -1, child: Text('Todos los niveles')), DropdownMenuItem(value: 0, child: Text('Verde · seguimiento ordinario')), DropdownMenuItem(value: 1, child: Text('Ámbar · atención')), DropdownMenuItem(value: 2, child: Text('Rojo · prioridad'))], onChanged: (value) => setState(() => _attentionFilter = value == null || value < 0 ? null : value)),
          if (_centerFilter != null || _groupFilter != null || _attentionFilter != null) TextButton.icon(onPressed: () => setState(() { _centerFilter = null; _groupFilter = null; _attentionFilter = null; }), icon: const Icon(Icons.clear), label: const Text('Limpiar filtros')),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final students = _repo.students(query: _query, centerId: _centerFilter, groupId: _groupFilter, attentionLevel: _attentionFilter); final professionals = _repo.professionals(query: _query, centerId: _centerFilter, attentionLevel: _attentionFilter); final centers = _repo.centers(query: _query);
    return Scaffold(appBar: AppBar(title: const Text('Fichas y personas'), leading: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back))), body: ListView(padding: const EdgeInsets.all(20), children: [
      Row(children: [Expanded(child: Text('Centros y fichas', style: Theme.of(context).textTheme.headlineSmall)), OutlinedButton.icon(onPressed: _addCenter, icon: const Icon(Icons.add_business), label: const Text('Centro'))]),
      const SizedBox(height: 8),
      TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), labelText: 'Buscar por ID, nombre, curso, notas o dirección', border: OutlineInputBorder()), onChanged: (value) => setState(() => _query = value.trim())),
      const SizedBox(height: 8),
      _filters(centers),
      const SizedBox(height: 8),
      ...centers.map((c) => ListTile(leading: _photoAvatar(c['photo_path'] as String?, Icons.school), title: Text(c['name'] as String), subtitle: Text('ID centro: ${c['id']}\n${c['address']}'), onTap: () => _editCenter(c), trailing: IconButton(onPressed: () => _deleteCenter(c), icon: const Icon(Icons.delete_outline), tooltip: 'Eliminar centro'))),
      const Divider(),
      Wrap(spacing: 8, children: [FilledButton.icon(onPressed: _addStudent, icon: const Icon(Icons.person_add), label: const Text('Nueva ficha alumno')), OutlinedButton.icon(onPressed: _addProfessional, icon: const Icon(Icons.badge), label: const Text('Nuevo profesional')), OutlinedButton.icon(onPressed: _importDocument, icon: const Icon(Icons.file_open), label: const Text('Importar documento'))]),
      const SizedBox(height: 16), Text('Alumnos', style: Theme.of(context).textTheme.titleLarge),
      if (students.isEmpty) const ListTile(title: Text('Todavía no hay fichas. Pulsa “Nueva ficha alumno”.')),
      ...students.map(_studentTile),
      const Divider(), Text('Profesionales', style: Theme.of(context).textTheme.titleLarge),
      if (professionals.isEmpty) const ListTile(title: Text('Todavía no hay profesionales registrados.')),
      ...professionals.map((item) => ListTile(leading: Row(mainAxisSize: MainAxisSize.min, children: [_AttentionDot(level: item.attentionLevel), const SizedBox(width: 8), const Icon(Icons.badge)]), title: Text(item.name), subtitle: Text('${item.role}${item.notes.isEmpty ? '' : '\n${item.notes}'}'), isThreeLine: item.notes.isNotEmpty, onTap: () => _editProfessional(item), trailing: Wrap(spacing: 0, children: [IconButton(onPressed: () => _editProfessional(item), icon: const Icon(Icons.edit_outlined), tooltip: 'Editar'), IconButton(onPressed: () => _deleteProfessional(item), icon: const Icon(Icons.delete_outline), tooltip: 'Eliminar')])))
    ]));
  }
}

class _AttentionDot extends StatelessWidget { const _AttentionDot({required this.level}); final int level; @override Widget build(BuildContext context) => Container(width: 14, height: 14, decoration: BoxDecoration(shape: BoxShape.circle, color: [Colors.green, Colors.amber, Colors.red][level.clamp(0, 2)])); }
