import 'package:flutter/material.dart';

import '../db/encrypted_database.dart';
import '../db/orientation_repository.dart';
import 'document_version_editor_page.dart';
import 'local_document_viewer_page.dart';

class DocumentVersionHistoryPage extends StatefulWidget {
  const DocumentVersionHistoryPage({required this.database, required this.studentId, required this.version, super.key});
  final EncryptedDatabase database;
  final String studentId;
  final Map<String, Object?> version;

  @override
  State<DocumentVersionHistoryPage> createState() => _DocumentVersionHistoryPageState();
}

class _DocumentVersionHistoryPageState extends State<DocumentVersionHistoryPage> {
  late final OrientationRepository _repository = OrientationRepository(widget.database);
  String? _message;

  List<Map<String, Object?>> get _items => _repository.documentVersionHistory(
        studentId: widget.studentId,
        type: widget.version['document_type'] as String? ?? '',
        title: widget.version['title'] as String? ?? '',
      );

  Future<void> _advance(Map<String, Object?> item) async {
    final current = item['status'] as String? ?? 'draft';
    final next = <String, String>{
      'draft': 'in_review',
      'in_review': 'validated',
      'validated': 'final',
      'final': 'signed',
      'signed': 'archived',
    }[current];
    if (next == null) return;
    try {
      _repository.transitionDocumentStatus(id: item['id'] as String, status: next, reviewedBy: 'Orientador local');
      if (mounted) setState(() => _message = 'Versión ${item['version']} avanzada a $next.');
    } catch (error) {
      if (mounted) setState(() => _message = 'No se puede cambiar el estado: $error');
    }
  }

  Future<void> _edit(Map<String, Object?> item) async {
    if ((item['content_json'] as String? ?? '').isEmpty) {
      setState(() => _message = 'Esta versión no tiene contenido estructurado editable.');
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => DocumentVersionEditorPage(database: widget.database, version: item)));
    if (mounted) setState(() {});
  }

  Future<void> _openViewer(Map<String, Object?> item) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LocalDocumentViewerPage(row: item, database: widget.database),
      ),
    );
    if (mounted) setState(() {});
  }

  Widget _versionCard(Map<String, Object?> item) {
    final hash = item['sha256'] as String? ?? '';
    final parent = item['parent_version_id'] as String? ?? '';
    final status = item['status'] as String? ?? 'draft';
    final shortHash = hash.isEmpty ? 'Sin SHA-256' : 'SHA-256: ${hash.substring(0, hash.length > 16 ? 16 : hash.length)}…';
    final hasContent = (item['content_json'] as String? ?? '').isNotEmpty;

    return Card(
      child: ListTile(
        leading: CircleAvatar(child: Text('${item['version']}')),
        title: Text('Versión ${item['version']} · $status'),
        subtitle: Text('${parent.isEmpty ? 'Versión inicial' : 'Derivada de otra versión'}\n$shortHash\n${item['file_path']}'),
        isThreeLine: true,
        trailing: Wrap(
          spacing: 2,
          children: [
            if ((item['file_path'] as String? ?? '').isNotEmpty)
              IconButton(
                onPressed: () => _openViewer(item),
                icon: const Icon(Icons.preview_outlined),
                tooltip: 'Abrir, verificar o relocalizar archivo',
              ),
            if (hasContent)
              IconButton(
                onPressed: () => _edit(item),
                icon: const Icon(Icons.edit_note),
                tooltip: 'Crear nueva versión',
              ),
            if (status != 'archived')
              IconButton(
                onPressed: () => _advance(item),
                icon: const Icon(Icons.arrow_forward),
                tooltip: 'Avanzar estado',
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Historial de versiones'),
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Volver',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.version['title'] as String? ?? 'Documento',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  Text('Tipo: ${widget.version['document_type']}'),
                  const Text('Las versiones anteriores se conservan y no se sobrescriben.'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (items.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('No hay versiones registradas.'),
              ),
            ),
          ...items.map(_versionCard),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                _message!,
                style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600),
              ),
            ),
        ],
      ),
    );
  }
}
