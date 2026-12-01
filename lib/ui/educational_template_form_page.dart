import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../db/encrypted_database.dart';
import '../db/orientation_repository.dart';
import '../services/educational_template_catalog.dart';

class EducationalTemplateFormPage extends StatefulWidget {
  const EducationalTemplateFormPage({required this.database, required this.template, super.key});
  final EncryptedDatabase database;
  final EducationalTemplate template;

  @override
  State<EducationalTemplateFormPage> createState() => _EducationalTemplateFormPageState();
}

class _EducationalTemplateFormPageState extends State<EducationalTemplateFormPage> {
  late final OrientationRepository _repository = OrientationRepository(widget.database);
  late final Map<String, TextEditingController> _controllers = {for (final field in widget.template.fields) field.key: TextEditingController()};
  bool _reviewed = false;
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
      final documentId = _repository.createDocumentVersion(studentId: studentId, type: widget.template.category, title: widget.template.title, contentHash: _contentHash());
      _repository.logAudit(eventType: 'educational_template_draft_saved', entityType: 'document_version', entityId: documentId, details: widget.template.title);
      if (mounted) setState(() => _message = 'Borrador guardado y vinculado al historial del alumno.');
    } catch (error) {
      if (mounted) setState(() => _message = 'No se pudo guardar el borrador: $error');
    }
  }

  Future<void> _exportMarkdown() async {
    if (!_reviewed) {
      setState(() => _message = 'Revisa los datos y marca la casilla antes de exportar.');
      return;
    }
    final lines = <String>['# ${widget.template.title}', '', '> Esquema de trabajo local. Comprobar siempre el modelo oficial vigente antes de emitirlo.', '', '**Comunidad Autónoma:** ${widget.template.community}', '**Tipo:** ${widget.template.category}', ''];
    for (final field in widget.template.fields) {
      lines.add('## ${field.label}');
      lines.add(_controllers[field.key]!.text.trim().isEmpty ? '_Sin cubrir_' : _controllers[field.key]!.text.trim());
      lines.add('');
    }
    final output = await FilePicker.saveFile(fileName: '${_safe(widget.template.category)}_${_safe(widget.template.community)}.md', bytes: Uint8List.fromList(utf8.encode(lines.join('\n'))));
    if (output != null && mounted) setState(() => _message = 'Documento Markdown exportado.');
  }

  String _contentHash() => _controllers.entries.map((entry) => '${entry.key}=${entry.value.text}').join('|');
  String _safe(String value) => value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9áéíóúÁÉÍÓÚñÑ_-]+'), '_');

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
          Wrap(spacing: 10, runSpacing: 10, children: [FilledButton.icon(onPressed: _saveDraft, icon: const Icon(Icons.save_outlined), label: const Text('Guardar borrador local')), OutlinedButton.icon(onPressed: _exportMarkdown, icon: const Icon(Icons.file_download_outlined), label: const Text('Exportar Markdown'))]),
          if (_message != null) Padding(padding: const EdgeInsets.only(top: 14), child: Text(_message!, style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600))),
        ]),
      );
}
