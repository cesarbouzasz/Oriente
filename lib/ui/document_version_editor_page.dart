import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';

import '../db/encrypted_database.dart';
import '../db/orientation_repository.dart';

class DocumentVersionEditorPage extends StatefulWidget {
  const DocumentVersionEditorPage({required this.database, required this.version, super.key});
  final EncryptedDatabase database;
  final Map<String, Object?> version;

  @override
  State<DocumentVersionEditorPage> createState() => _DocumentVersionEditorPageState();
}

class _DocumentVersionEditorPageState extends State<DocumentVersionEditorPage> {
  late final OrientationRepository _repository = OrientationRepository(widget.database);
  late final Map<String, TextEditingController> _controllers = _initialControllers();
  bool _reviewed = false;
  String? _message;

  Map<String, TextEditingController> _initialControllers() {
    final raw = widget.version['content_json'] as String? ?? '';
    Map<String, dynamic> values = {};
    if (raw.isNotEmpty) {
      try {
        values = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      } catch (_) {
        values = {};
      }
    }
    return {for (final entry in values.entries) entry.key: TextEditingController(text: '${entry.value ?? ''}')};
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _saveNewVersion() async {
    if (!_reviewed) {
      setState(() => _message = 'Revisa el contenido antes de crear una nueva versión.');
      return;
    }
    final studentId = widget.version['student_id'] as String? ?? '';
    if (studentId.isEmpty || _controllers.isEmpty) {
      setState(() => _message = 'Esta versión no contiene contenido estructurado editable.');
      return;
    }
    try {
      final values = {for (final entry in _controllers.entries) entry.key: entry.value.text.trim()};
      final contentJson = jsonEncode(values);
      final digest = sha256.convert(utf8.encode(contentJson)).toString();
      final id = _repository.createDocumentVersion(studentId: studentId, type: widget.version['document_type'] as String? ?? 'Documento', title: widget.version['title'] as String? ?? 'Documento educativo', contentHash: digest, sha256: digest, parentVersionId: widget.version['id'] as String? ?? '', templateId: widget.version['template_id'] as String? ?? '', templateCommunity: widget.version['template_community'] as String? ?? '', contentJson: contentJson);
      _repository.logAudit(eventType: 'educational_template_version_created', entityType: 'document_version', entityId: id, details: 'Padre: ${widget.version['id']} · SHA-256 $digest');
      if (mounted) {
        setState(() => _message = 'Nueva versión creada como borrador. La versión anterior se conserva intacta.');
      }
    } catch (error) {
      if (mounted) setState(() => _message = 'No se pudo crear la nueva versión: $error');
    }
  }

  String _label(String key) => key.replaceAll('_', ' ').split(' ').map((word) => word.isEmpty ? word : '${word[0].toUpperCase()}${word.substring(1)}').join(' ');

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('Editar ${widget.version['title']}'), leading: IconButton(onPressed: () => Navigator.pop(context, true), icon: const Icon(Icons.arrow_back), tooltip: 'Volver')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Nueva versión documental', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text('Versión actual: v${widget.version['version']} · Estado: ${widget.version['status']}'),
            Text('La edición nunca sobrescribe la versión anterior; crea una nueva versión enlazada.'),
            if ((widget.version['template_community'] as String? ?? '').isNotEmpty) Text('Comunidad: ${widget.version['template_community']}'),
          ]))),
          const SizedBox(height: 16),
          if (_controllers.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('Este documento no contiene un formulario estructurado editable.'))),
          ..._controllers.entries.map((entry) => Padding(padding: const EdgeInsets.only(bottom: 14), child: TextField(controller: entry.value, minLines: 1, maxLines: 6, decoration: InputDecoration(labelText: _label(entry.key), border: const OutlineInputBorder())))),
          Card(color: Theme.of(context).colorScheme.errorContainer, child: CheckboxListTile(value: _reviewed, onChanged: (value) => setState(() => _reviewed = value ?? false), title: const Text('He revisado los cambios'), subtitle: const Text('La nueva versión se guardará como borrador y deberá seguir el flujo de validación.'))),
          const SizedBox(height: 12),
          FilledButton.icon(onPressed: _saveNewVersion, icon: const Icon(Icons.library_add_outlined), label: const Text('Crear nueva versión')),
          if (_message != null) Padding(padding: const EdgeInsets.only(top: 14), child: Text(_message!, style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600))),
        ]),
      );
}
