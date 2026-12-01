import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../db/encrypted_database.dart';
import '../db/orientation_repository.dart';
import '../services/educational_template_catalog.dart';
import '../services/educational_template_export_service.dart';
import '../services/portable_storage_service.dart';

class EducationalTemplateFormPage extends StatefulWidget {
  const EducationalTemplateFormPage({required this.database, required this.template, super.key});
  final EncryptedDatabase database;
  final EducationalTemplate template;

  @override
  State<EducationalTemplateFormPage> createState() => _EducationalTemplateFormPageState();
}

class _EducationalTemplateFormPageState extends State<EducationalTemplateFormPage> {
  late final OrientationRepository _repository = OrientationRepository(widget.database);
  final _exporter = EducationalTemplateExportService();
  final _portableStorage = PortableStorageService();
  late final Map<String, TextEditingController> _controllers = {for (final field in widget.template.fields) field.key: TextEditingController()};
  bool _reviewed = false;
  String _format = 'pdf';
  String? _message;

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _saveDraft() async {
    if (!_reviewed) {
      setState(() => _message = 'Marca la revisión cuando hayas comprobado los datos antes de guardar.');
      return;
    }
    final studentId = _controllers['student_id']?.text.trim() ?? '';
    if (studentId.isEmpty) {
      setState(() => _message = 'El borrador se puede exportar, pero para vincularlo a un alumno debes cubrir el ID único de la persona.');
      return;
    }
    try {
      final values = {for (final field in widget.template.fields) field.key: _controllers[field.key]!.text.trim()};
      final contentJson = jsonEncode(values);
      final digest = sha256.convert(utf8.encode(contentJson)).toString();
      final documentId = _repository.createDocumentVersion(studentId: studentId, type: widget.template.category, title: widget.template.title, contentHash: digest, sha256: digest, templateId: '${widget.template.community}:${widget.template.category}', templateCommunity: widget.template.community, contentJson: contentJson);
      _repository.logAudit(eventType: 'educational_template_draft_saved', entityType: 'document_version', entityId: documentId, details: '${widget.template.title} · SHA-256 $digest');
      if (mounted) setState(() => _message = 'Borrador guardado con contenido estructurado y SHA-256: ${digest.substring(0, 16)}…');
    } catch (error) {
      if (mounted) setState(() => _message = 'No se pudo guardar el borrador: $error');
    }
  }

  Future<void> _exportSelected() async {
    if (!_reviewed) {
      setState(() => _message = 'Revisa los datos y marca la casilla antes de exportar.');
      return;
    }
    try {
      final values = {for (final field in widget.template.fields) field.key: _controllers[field.key]!.text.trim()};
      final contentJson = jsonEncode(values);
      final contentDigest = sha256.convert(utf8.encode(contentJson)).toString();
      final bytes = await _exporter.buildBytes(format: _format, template: widget.template, values: values);
      await _portableStorage.ensureFolders();
      final root = await _portableStorage.root();
      final fileName = '${_safe(widget.template.category)}_${_safe(widget.template.community)}_${DateTime.now().millisecondsSinceEpoch}.$_format';
      final file = await File(p.join(root.path, 'documentos', fileName)).writeAsBytes(bytes, flush: true);
      final relativePath = await _portableStorage.relativePath(file.path);
      final fileDigest = sha256.convert(bytes).toString();
      final studentId = _controllers['student_id']?.text.trim() ?? '';
      if (studentId.isNotEmpty) {
        final documentId = _repository.createDocumentVersion(studentId: studentId, type: widget.template.category, title: widget.template.title, path: relativePath, contentHash: contentDigest, sha256: fileDigest, templateId: '${widget.template.community}:${widget.template.category}', templateCommunity: widget.template.community, contentJson: contentJson);
        _repository.logAudit(eventType: 'educational_template_exported', entityType: 'document_version', entityId: documentId, details: '${_format.toUpperCase()} · $relativePath · SHA-256 $fileDigest');
      }
      if (mounted) setState(() => _message = 'Ficha exportada en ${_format.toUpperCase()} y guardada en CercanoOrienteData/documentos. SHA-256: ${fileDigest.substring(0, 16)}…');
    } catch (error) {
      if (mounted) setState(() => _message = 'No se pudo exportar la ficha: $error');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.template.title), leading: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back), tooltip: 'Volver')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Formulario estructurado', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(widget.template.description),
            const SizedBox(height: 8),
            Text(widget.template.validation, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ]))),
          const SizedBox(height: 16),
          ...widget.template.fields.map((field) => Padding(padding: const EdgeInsets.only(bottom: 14), child: TextField(controller: _controllers[field.key], minLines: field.type == 'multiline' ? 3 : 1, maxLines: field.type == 'multiline' ? 7 : 1, decoration: InputDecoration(labelText: '${field.label}${field.required ? ' *' : ''}', helperText: field.type == 'date' ? 'Formato recomendado: AAAA-MM-DD' : null, border: const OutlineInputBorder())))),
          Card(color: Theme.of(context).colorScheme.errorContainer, child: CheckboxListTile(value: _reviewed, onChanged: (value) => setState(() => _reviewed = value ?? false), title: const Text('He revisado los datos antes de guardar o exportar'), subtitle: const Text('La aplicación propone campos, pero la responsabilidad de verificar el contenido y el modelo oficial corresponde al profesional.'))),
          const SizedBox(height: 12),
          Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [FilledButton.icon(onPressed: _saveDraft, icon: const Icon(Icons.save_outlined), label: const Text('Guardar borrador local')), SizedBox(width: 180, child: DropdownButtonFormField<String>(value: _format, decoration: const InputDecoration(labelText: 'Formato de exportación', border: OutlineInputBorder()), items: const [DropdownMenuItem(value: 'pdf', child: Text('PDF')), DropdownMenuItem(value: 'docx', child: Text('Word / DOCX')), DropdownMenuItem(value: 'odt', child: Text('OpenDocument / ODT')), DropdownMenuItem(value: 'xlsx', child: Text('Excel / XLSX')), DropdownMenuItem(value: 'ods', child: Text('OpenDocument / ODS')), DropdownMenuItem(value: 'csv', child: Text('CSV'))], onChanged: (value) { if (value != null) setState(() => _format = value); })), OutlinedButton.icon(onPressed: _exportSelected, icon: const Icon(Icons.file_download_outlined), label: const Text('Exportar ficha'))]),
          if (_message != null) Padding(padding: const EdgeInsets.only(top: 14), child: Text(_message!, style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600))),
        ]),
      );

  String _safe(String value) => value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9áéíóúÁÉÍÓÚñÑ_-]+'), '_');
}
