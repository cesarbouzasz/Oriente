import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:crypto/crypto.dart';

import '../db/encrypted_database.dart';
import '../db/orientation_repository.dart';
import '../models/orientation_models.dart';
import '../models/signing_models.dart';
import '../services/report_export_service.dart';
import '../services/pades_signing_service.dart';
import 'document_version_editor_page.dart';
import 'document_version_history_page.dart';
import 'local_document_viewer_page.dart';

class StudentCasePage extends StatefulWidget {
  const StudentCasePage({required this.database, required this.student, super.key});
  final EncryptedDatabase database;
  final Student student;
  @override
  State<StudentCasePage> createState() => _StudentCasePageState();
}

class _StudentCasePageState extends State<StudentCasePage> {
  late final OrientationRepository _repo = OrientationRepository(widget.database);
  final _reports = ReportExportService();
  final _pades = PadesSigningService();
  final _caseSearch = TextEditingController();
  String _caseQuery = '';

  @override
  void dispose() {
    _caseSearch.dispose();
    super.dispose();
  }

  List<Map<String, Object?>> _filterRows(List<Map<String, Object?>> rows) {
    final query = _caseQuery.trim().toLowerCase();
    if (query.isEmpty) return rows;
    return rows.where((row) => row.values.any((value) => '${value ?? ''}'.toLowerCase().contains(query))).toList();
  }

  int _caseRecordCount() => _repo.caseTimeline(widget.student.id).length + _repo.legalContacts(widget.student.id).length + _repo.communications(widget.student.id).length + _repo.documentVersions(widget.student.id).length + _repo.evaluations(widget.student.id).length + _repo.protocols(widget.student.id).length + _repo.absences(widget.student.id).length + _repo.groupInterventions(widget.student.id).length;

  Widget _caseSummary() {
    final values = <String, int>{
      'Actuaciones': _repo.caseTimeline(widget.student.id).length,
      'Contactos': _repo.legalContacts(widget.student.id).length,
      'Comunicaciones': _repo.communications(widget.student.id).length,
      'Documentos': _repo.documentVersions(widget.student.id).length,
      'Evaluaciones': _repo.evaluations(widget.student.id).length,
      'Protocolos': _repo.protocols(widget.student.id).length,
      'Absentismo': _repo.absences(widget.student.id).length,
      'Grupos': _repo.groupInterventions(widget.student.id).length,
    };
    return Wrap(spacing: 6, runSpacing: 6, children: values.entries.map((entry) => Chip(avatar: const Icon(Icons.circle, size: 10), label: Text('${entry.key}: ${entry.value}'))).toList());
  }

  Future<void> _exportCaseReport() async {
    try {
      final output = await _reports.exportStudentCasePdf(student: widget.student, timeline: _repo.caseTimeline(widget.student.id), contacts: _repo.legalContacts(widget.student.id), communications: _repo.communications(widget.student.id), documents: _repo.documentVersions(widget.student.id), evaluations: _repo.evaluations(widget.student.id), protocols: _repo.protocols(widget.student.id), absences: _repo.absences(widget.student.id), groups: _repo.groupInterventions(widget.student.id), identity: _repo.identity());
      _repo.createDocumentVersion(studentId: widget.student.id, type: 'Informe integral del caso', title: 'Informe integral del caso · ${DateTime.now().toLocal().toIso8601String().substring(0, 10)}', path: output?.toString() ?? '');
      _repo.logAudit(eventType: 'case_report_exported', entityType: 'student', entityId: widget.student.id, details: output?.toString() ?? 'Informe PDF generado');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Informe PDF generado y guardado localmente.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo generar el informe: $error')));
    }
  }

  Future<void> _exportCaseMarkdown() async {
    final output = await _reports.exportStudentCaseMarkdown(student: widget.student, timeline: _repo.caseTimeline(widget.student.id), contacts: _repo.legalContacts(widget.student.id), communications: _repo.communications(widget.student.id), documents: _repo.documentVersions(widget.student.id), evaluations: _repo.evaluations(widget.student.id), protocols: _repo.protocols(widget.student.id), absences: _repo.absences(widget.student.id), groups: _repo.groupInterventions(widget.student.id));
    _repo.logAudit(eventType: 'case_report_exported', entityType: 'student', entityId: widget.student.id, details: 'Markdown · ${output ?? 'cancelado'}');
    if (mounted && output != null) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Expediente Markdown exportado.')));
  }

  Future<void> _exportCaseCsv() async {
    final output = await _reports.exportStudentCaseCsv(student: widget.student, timeline: _repo.caseTimeline(widget.student.id), contacts: _repo.legalContacts(widget.student.id), communications: _repo.communications(widget.student.id), documents: _repo.documentVersions(widget.student.id), evaluations: _repo.evaluations(widget.student.id), protocols: _repo.protocols(widget.student.id), absences: _repo.absences(widget.student.id), groups: _repo.groupInterventions(widget.student.id));
    _repo.logAudit(eventType: 'case_report_exported', entityType: 'student', entityId: widget.student.id, details: 'CSV · ${output ?? 'cancelado'}');
    if (mounted && output != null) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Expediente CSV exportado.')));
  }

  Future<String?> _certificatePassword() async {
    final controller = TextEditingController();
    final password = await showDialog<String>(context: context, builder: (context) => AlertDialog(title: const Text('Contraseña del certificado'), content: TextField(controller: controller, obscureText: true, decoration: const InputDecoration(labelText: 'Contraseña del archivo .p12/.pfx')), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('Continuar'))]));
    controller.dispose();
    return password;
  }

  Future<void> _signCaseReport() async {
    final selected = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['p12', 'pfx']);
    if (selected == null || selected.isEmpty) return;
    final file = selected.single;
    final bytes = file.path == null ? null : await File(file.path!).readAsBytes();
    if (bytes == null || bytes.isEmpty) return;
    final password = await _certificatePassword();
    if (password == null || password.isEmpty) return;
    try {
      final info = await _pades.inspectCertificate(p12Bytes: bytes, password: password);
      if (!info.vigente || !info.keyUsageOk || info.revocado) throw StateError(info.validationError ?? 'El certificado no está vigente, no permite firma digital/no repudio o está revocado.');
      if (!mounted) return;
      final subject = info.subjectCn ?? 'Titular no identificado';
      final issuer = info.issuerCn ?? 'Emisor no identificado';
      final proceed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(title: const Text('Confirmar firma PAdES'), content: Text('Firmante: $subject\nEmisor: $issuer\nVálido hasta: ${info.notAfter?.toLocal() ?? 'desconocido'}\n\nSe generará un documento FINAL firmado. La contraseña no se guardará.'), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Firmar documento'))])) ?? false;
      if (!proceed) return;
      final identity = _repo.identity();
      final pdf = await _reports.buildStudentCasePdf(student: widget.student, timeline: _repo.caseTimeline(widget.student.id), contacts: _repo.legalContacts(widget.student.id), communications: _repo.communications(widget.student.id), documents: _repo.documentVersions(widget.student.id), evaluations: _repo.evaluations(widget.student.id), protocols: _repo.protocols(widget.student.id), absences: _repo.absences(widget.student.id), groups: _repo.groupInterventions(widget.student.id), identity: identity);
      final signed = await _pades.signPdf(pdfBytes: pdf, p12Bytes: bytes, password: password, signerName: subject, reason: 'Informe de seguimiento del caso', location: identity.centerName);
      final output = await FilePicker.saveFile(fileName: 'informe_caso_${widget.student.name.replaceAll(RegExp(r'[^a-zA-Z0-9_-]+'), '_').toLowerCase()}_firmado.pdf', bytes: signed);
      final profileId = sha256.convert(bytes).toString().substring(0, 32);
      _repo.saveSigningProfile(SigningProfile(id: profileId, label: subject, subject: subject, issuer: issuer, serialNumber: info.serialNumber ?? '', notBefore: info.notBefore ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true), notAfter: info.notAfter ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true), certificatePath: file.path ?? ''));
      _repo.addSignedDocumentVersion(studentId: widget.student.id, type: 'Informe de seguimiento', title: 'Informe completo del caso', version: 1, path: output?.toString() ?? '', profileId: profileId, subject: subject, sha256: sha256.convert(signed).toString());
      _repo.logAudit(eventType: 'document_signed', entityType: 'student', entityId: widget.student.id, details: 'PAdES-BES · SHA-256 ${sha256.convert(signed)}');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PDF PAdES firmado y registrado como versión final.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo firmar el PDF: $error')));
    }
  }
  Future<Map<String, String>?> _form(BuildContext context, String title, List<(String, String)> fields, {Map<String, String> initial = const {}}) async {
    final controllers = {for (final field in fields) field.$1: TextEditingController(text: initial[field.$1] ?? '')};
    final result = await showDialog<Map<String, String>>(context: context, builder: (context) => AlertDialog(title: Text(title), content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: fields.map((field) => Padding(padding: const EdgeInsets.only(bottom: 10), child: TextField(controller: controllers[field.$1], maxLines: field.$1 == 'notes' || field.$1 == 'description' || field.$1 == 'summary' || field.$1 == 'observation' ? 3 : 1, decoration: InputDecoration(labelText: field.$2)))).toList())), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, {for (final entry in controllers.entries) entry.key: entry.value.text.trim()}), child: const Text('Guardar'))]));
    for (final controller in controllers.values) { controller.dispose(); }
    return result;
  }

  Future<void> _addTimeline() async {
    final data = await _form(context, 'Nueva actuación en el historial', [('title', 'Título'), ('type', 'Tipo: derivación, entrevista, evaluación…'), ('description', 'Descripción')]);
    if (data == null || data['title']!.isEmpty) return;
    _repo.addCaseEvent(studentId: widget.student.id, type: data['type']!, title: data['title']!, description: data['description']!); setState(() {});
  }

  Future<void> _addContact() async {
    final data = await _form(context, 'Nuevo tutor o contacto legal', [('name', 'Nombre'), ('relationship', 'Relación'), ('phone', 'Teléfono'), ('email', 'Correo electrónico'), ('legalRole', 'Rol legal/custodia'), ('notes', 'Notas')]);
    if (data == null || data['name']!.isEmpty) return;
    _repo.addLegalContact(studentId: widget.student.id, name: data['name']!, relationship: data['relationship']!, phone: data['phone']!, email: data['email']!, legalRole: data['legalRole']!, notes: data['notes']!); setState(() {});
  }

  Future<void> _addCommunication() async {
    final data = await _form(context, 'Registrar comunicación', [('channel', 'Canal: llamada, correo, reunión…'), ('recipient', 'Destinatario'), ('summary', 'Resumen'), ('agreements', 'Acuerdos y próxima acción'), ('status', 'Estado: pendiente, recibida, sin respuesta')]);
    if (data == null || data['summary']!.isEmpty) return;
    _repo.addCommunication(studentId: widget.student.id, channel: data['channel']!, recipient: data['recipient']!, summary: data['summary']!, agreements: data['agreements']!, status: data['status']!.isEmpty ? 'pendiente' : data['status']!); setState(() {});
  }

  Future<void> _addDocument() async {
    final file = await FilePicker.pickFiles(type: FileType.any);
    final data = await _form(context, 'Nueva versión documental', [('type', 'Tipo: informe, dictamen, ACIS, PTI…'), ('title', 'Título')]);
    if (data == null || data['title']!.isEmpty) return;
    _repo.createDocumentVersion(studentId: widget.student.id, type: data['type']!, title: data['title']!, path: file?.single.path ?? ''); setState(() {});
  }

  Future<void> _advanceDocument(Map<String, Object?> row) async {
    final status = row['status'] as String? ?? 'draft';
    final next = <String, String>{'draft': 'in_review', 'in_review': 'validated', 'validated': 'final', 'final': 'signed', 'signed': 'archived'}[status];
    if (next == null) return;
    try {
      _repo.transitionDocumentStatus(id: row['id'] as String, status: next, reviewedBy: 'Orientador local');
      if (mounted) setState(() {});
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se puede avanzar la versión: $error')));
    }
  }

  Future<void> _editDocument(Map<String, Object?> row) async {
    if ((row['content_json'] as String? ?? '').isEmpty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Esta versión no contiene un formulario estructurado editable.')));
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => DocumentVersionEditorPage(database: widget.database, version: row)));
    if (mounted) setState(() {});
  }

  Future<void> _addEvaluation() async {
    final data = await _form(context, 'Registrar evaluación', [('instrument', 'Instrumento o prueba'), ('area', 'Área evaluada'), ('directScore', 'Puntuación directa'), ('scaledScore', 'Puntuación escalar'), ('percentile', 'Percentil'), ('notes', 'Interpretación/observaciones')]);
    if (data == null || data['instrument']!.isEmpty) return;
    _repo.addEvaluation(studentId: widget.student.id, instrument: data['instrument']!, area: data['area']!, directScore: data['directScore']!, scaledScore: data['scaledScore']!, percentile: data['percentile']!, notes: data['notes']!); setState(() {});
  }

  Future<void> _addProtocol() async {
    final data = await _form(context, 'Activar protocolo', [('type', 'Protocolo: acoso, absentismo, protección…'), ('phase', 'Fase'), ('status', 'Estado: activo, pausado, cerrado'), ('notes', 'Actuaciones y notas')]);
    if (data == null || data['type']!.isEmpty) return;
    _repo.addProtocol(studentId: widget.student.id, type: data['type']!, phase: data['phase']!.isEmpty ? 'Detección' : data['phase']!, status: data['status']!.isEmpty ? 'activo' : data['status']!, notes: data['notes']!); setState(() {});
  }

  Future<void> _addAbsence() async {
    final data = await _form(context, 'Registrar falta', [('classification', 'Clasificación: justificada, injustificada, parcial'), ('minutes', 'Minutos'), ('notes', 'Notas')]);
    if (data == null) return;
    _repo.addAbsence(studentId: widget.student.id, classification: data['classification']!.isEmpty ? 'injustificada' : data['classification']!, minutes: int.tryParse(data['minutes']!) ?? 0, notes: data['notes']!); setState(() {});
  }

  Future<void> _addGroup() async {
    final data = await _form(context, 'Registrar sesión grupal', [('program', 'Programa'), ('attendance', 'Asistencia: presente, ausente'), ('observation', 'Observación del alumno'), ('material', 'Material asociado')]);
    if (data == null || data['program']!.isEmpty) return;
    _repo.addGroupIntervention(studentId: widget.student.id, program: data['program']!, attendance: data['attendance']!.isEmpty ? 'presente' : data['attendance']!, observation: data['observation']!, material: data['material']!); setState(() {});
  }

  Future<void> _delete(String type, String id) async {
    final ok = await showDialog<bool>(context: context, builder: (context) => AlertDialog(title: const Text('Confirmar eliminación'), content: Text('¿Quieres borrar este registro de $type? Esta operación quedará registrada en la auditoría.'), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Borrar'))])) ?? false;
    if (!ok) return;
    switch (type) { case 'actuaciones': _repo.deleteCaseEvent(id); case 'contactos': _repo.deleteLegalContact(id); case 'comunicaciones': _repo.deleteCommunication(id); case 'evaluaciones': _repo.deleteEvaluation(id); case 'protocolos': _repo.deleteProtocol(id); case 'absentismo': _repo.deleteAbsence(id); case 'intervenciones grupales': _repo.deleteGroupIntervention(id); }
    if (mounted) setState(() {});
  }

  Future<void> _editEntity(String type, Map<String, Object?> row) async {
    final fields = switch (type) {
      'actuaciones' => [('title', 'Título'), ('type', 'Tipo'), ('description', 'Descripción')],
      'contactos' => [('name', 'Nombre'), ('relationship', 'Relación'), ('phone', 'Teléfono'), ('email', 'Correo'), ('legalRole', 'Rol legal'), ('notes', 'Notas')],
      'comunicaciones' => [('channel', 'Canal'), ('recipient', 'Destinatario'), ('summary', 'Resumen'), ('agreements', 'Acuerdos'), ('status', 'Estado')],
      'evaluaciones' => [('instrument', 'Instrumento'), ('area', 'Área'), ('directScore', 'Puntuación directa'), ('scaledScore', 'Puntuación escalar'), ('percentile', 'Percentil'), ('notes', 'Notas')],
      'protocolos' => [('type', 'Protocolo'), ('phase', 'Fase'), ('status', 'Estado'), ('notes', 'Notas')],
      'absentismo' => [('classification', 'Clasificación'), ('minutes', 'Minutos'), ('notes', 'Notas')],
      _ => [('program', 'Programa'), ('attendance', 'Asistencia'), ('observation', 'Observación'), ('material', 'Material')],
    };
    final initial = <String, String>{};
    for (final field in fields) {
      final key = field.$1 == 'legalRole' ? 'legal_role' : field.$1 == 'directScore' ? 'direct_score' : field.$1 == 'scaledScore' ? 'scaled_score' : field.$1;
      initial[field.$1] = '${row[key] ?? ''}';
    }
    final data = await _form(context, 'Editar $type', fields, initial: initial);
    if (data == null) return;
    final id = row['id'] as String;
    switch (type) {
      case 'actuaciones': _repo.updateCaseEvent(id: id, type: data['type'] ?? '', title: data['title'] ?? '', description: data['description'] ?? '');
      case 'contactos': _repo.updateLegalContact(id: id, name: data['name'] ?? '', relationship: data['relationship'] ?? '', phone: data['phone'] ?? '', email: data['email'] ?? '', legalRole: data['legalRole'] ?? '', notes: data['notes'] ?? '');
      case 'comunicaciones': _repo.updateCommunication(id: id, channel: data['channel'] ?? '', recipient: data['recipient'] ?? '', summary: data['summary'] ?? '', agreements: data['agreements'] ?? '', status: data['status'] ?? 'pending');
      case 'evaluaciones': _repo.updateEvaluation(id: id, instrument: data['instrument'] ?? '', area: data['area'] ?? '', directScore: data['directScore'] ?? '', scaledScore: data['scaledScore'] ?? '', percentile: data['percentile'] ?? '', notes: data['notes'] ?? '');
      case 'protocolos': _repo.updateProtocol(id: id, type: data['type'] ?? '', phase: data['phase'] ?? '', status: data['status'] ?? '', notes: data['notes'] ?? '');
      case 'absentismo': _repo.updateAbsence(id: id, classification: data['classification'] ?? '', minutes: int.tryParse(data['minutes'] ?? '') ?? 0, notes: data['notes'] ?? '');
      case 'intervenciones grupales': _repo.updateGroupIntervention(id: id, program: data['program'] ?? '', attendance: data['attendance'] ?? '', observation: data['observation'] ?? '', material: data['material'] ?? '');
    }
    if (mounted) setState(() {});
  }

  Widget _actions(String type, Map<String, Object?> row) => Wrap(spacing: 0, children: [IconButton(onPressed: () => _editEntity(type, row), icon: const Icon(Icons.edit_outlined), tooltip: 'Editar registro'), IconButton(onPressed: () => _delete(type, row['id'] as String), icon: const Icon(Icons.delete_outline), color: Colors.red, tooltip: 'Borrar registro')]);

  @override
  Widget build(BuildContext context) => DefaultTabController(length: 8, child: Scaffold(appBar: AppBar(title: Text(widget.student.name), actions: [PopupMenuButton<String>(tooltip: 'Exportar expediente', onSelected: (value) { if (value == 'markdown') _exportCaseMarkdown(); if (value == 'csv') _exportCaseCsv(); }, itemBuilder: (context) => const [PopupMenuItem(value: 'markdown', child: Text('Exportar Markdown')), PopupMenuItem(value: 'csv', child: Text('Exportar CSV'))]), IconButton(onPressed: _exportCaseReport, icon: const Icon(Icons.picture_as_pdf), tooltip: 'Generar informe completo PDF'), IconButton(onPressed: _signCaseReport, icon: const Icon(Icons.draw_outlined), tooltip: 'Firmar PDF con certificado PAdES')], bottom: const TabBar(isScrollable: true, tabs: [Tab(text: 'Línea de tiempo'), Tab(text: 'Contactos'), Tab(text: 'Comunicaciones'), Tab(text: 'Documentos'), Tab(text: 'Evaluación'), Tab(text: 'Protocolos'), Tab(text: 'Absentismo'), Tab(text: 'Grupos')])), body: Column(children: [Padding(padding: const EdgeInsets.fromLTRB(18, 12, 18, 4), child: Column(children: [Row(children: [Expanded(child: TextField(controller: _caseSearch, onChanged: (value) => setState(() => _caseQuery = value), decoration: const InputDecoration(prefixIcon: Icon(Icons.search), labelText: 'Buscar dentro del expediente', hintText: 'Nombre, fecha, estado, texto o identificador', suffixIcon: Icon(Icons.filter_alt_outlined)))), const SizedBox(width: 12), Chip(label: Text('${_caseRecordCount()} registros'))]), const SizedBox(height: 8), _caseSummary()])), Expanded(child: TabBarView(children: [_timeline(), _contacts(), _communications(), _documents(), _evaluations(), _protocols(), _absences(), _groups()]))])));

  Widget _panel(String title, IconData icon, List<Map<String, Object?>> items, VoidCallback onAdd, Widget Function(Map<String, Object?>) item) => ListView(padding: const EdgeInsets.all(18), children: [Row(children: [Icon(icon), const SizedBox(width: 10), Expanded(child: Text(title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800))), FilledButton.icon(onPressed: onAdd, icon: const Icon(Icons.add), label: const Text('Añadir'))]), const SizedBox(height: 12), if (items.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(20), child: Text('Todavía no hay registros.'))) else ...items.map(item)]);

  Widget _timeline() => _panel('Historial completo del caso', Icons.timeline, _filterRows(_repo.caseTimeline(widget.student.id)), _addTimeline, (row) => Card(child: ListTile(leading: const Icon(Icons.event_note), title: Text('${row['title']}'), subtitle: Text('${row['event_type']} · ${row['event_date']}\n${row['description']}'), trailing: _actions('actuaciones', row))));
  Widget _contacts() => _panel('Tutores legales y contactos', Icons.family_restroom, _filterRows(_repo.legalContacts(widget.student.id)), _addContact, (row) => Card(child: ListTile(leading: const Icon(Icons.person), title: Text('${row['name']} · ${row['relationship']}'), subtitle: Text('${row['phone']}  ${row['email']}\nRol: ${row['legal_role']}\n${row['notes']}'), trailing: _actions('contactos', row))));
  Widget _communications() => _panel('Comunicaciones y seguimiento', Icons.forum_outlined, _filterRows(_repo.communications(widget.student.id)), _addCommunication, (row) => Card(child: ListTile(leading: const Icon(Icons.contact_phone), title: Text('${row['channel']} · ${row['recipient']}'), subtitle: Text('${row['communication_date']} · Estado: ${row['status']}\n${row['summary']}\nAcuerdos: ${row['agreements']}'), trailing: _actions('comunicaciones', row))));
  Widget _documents() => _panel('Versiones de documentos', Icons.folder_copy_outlined, _filterRows(_repo.documentVersions(widget.student.id)), _addDocument, (row) => Card(child: ListTile(onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LocalDocumentViewerPage(row: row, database: widget.database))), leading: const Icon(Icons.description), title: Text('${row['title']} · v${row['version']}'), subtitle: Text('${row['document_type']} · ${row['status']}\n${row['file_path']}'), trailing: Wrap(spacing: 2, children: [IconButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DocumentVersionHistoryPage(database: widget.database, studentId: widget.student.id, version: row))), icon: const Icon(Icons.account_tree_outlined), tooltip: 'Ver historial completo'), const Icon(Icons.arrow_forward_ios, size: 16)]))));
  Widget _evaluations() => _panel('Evaluación psicopedagógica', Icons.analytics_outlined, _filterRows(_repo.evaluations(widget.student.id)), _addEvaluation, (row) => Card(child: ListTile(leading: const Icon(Icons.assessment), title: Text('${row['instrument']} · ${row['area']}'), subtitle: Text('Directa: ${row['direct_score']} · Escalar: ${row['scaled_score']} · Percentil: ${row['percentile']}\n${row['notes']}'), trailing: _actions('evaluaciones', row))));
  Widget _protocols() => _panel('Protocolos y actuaciones', Icons.shield_outlined, _filterRows(_repo.protocols(widget.student.id)), _addProtocol, (row) => Card(child: ListTile(leading: const Icon(Icons.policy), title: Text('${row['protocol_type']} · ${row['phase']}'), subtitle: Text('Estado: ${row['status']}\n${row['notes']}'), trailing: _actions('protocolos', row))));
  Widget _absences() => _panel('Absentismo', Icons.event_busy, _filterRows(_repo.absences(widget.student.id)), _addAbsence, (row) => Card(child: ListTile(leading: const Icon(Icons.warning_amber), title: Text('${row['absence_date']} · ${row['classification']}'), subtitle: Text('${row['minutes']} minutos\n${row['notes']}'), trailing: _actions('absentismo', row))));
  Widget _groups() => _panel('Intervención grupal', Icons.groups_2_outlined, _filterRows(_repo.groupInterventions(widget.student.id)), _addGroup, (row) => Card(child: ListTile(leading: const Icon(Icons.groups), title: Text('${row['program']} · ${row['attendance']}'), subtitle: Text('${row['session_date']}\n${row['observation']}\nMaterial: ${row['material']}'), trailing: _actions('intervenciones grupales', row))));
}
