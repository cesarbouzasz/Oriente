import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../db/encrypted_database.dart';
import '../db/orientation_repository.dart';
import '../services/backup_service.dart';

class AuditPage extends StatefulWidget {
  const AuditPage({required this.database, super.key});
  final EncryptedDatabase database;

  @override
  State<AuditPage> createState() => _AuditPageState();
}

class _AuditPageState extends State<AuditPage> {
  late final _repository = OrientationRepository(widget.database);
  final _backupService = BackupService();
  final _queryController = TextEditingController();
  String _eventFilter = 'Todos';
  String? _message;
  Map<String, bool> _backupStatus = {};

  @override
  void initState() {
    super.initState();
    _verifyBackups();
  }

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  Future<void> _verifyBackups() async {
    final statuses = <String, bool>{};
    for (final row in _repository.backupRecords()) {
      final path = row['path'] as String? ?? '';
      if (path.isNotEmpty) statuses[path] = await _backupService.verifyBackup(path);
    }
    if (mounted) setState(() => _backupStatus = statuses);
  }

  List<Map<String, Object?>> _filteredEntries() {
    final query = _queryController.text.trim().toLowerCase();
    return _repository.auditLog(limit: 500).where((entry) {
      final event = entry['event_type'] as String? ?? '';
      final text = '${entry['event_type']} ${entry['entity_type']} ${entry['entity_id']} ${entry['details']} ${entry['created_at']}'.toLowerCase();
      return (_eventFilter == 'Todos' || event == _eventFilter) && (query.isEmpty || text.contains(query));
    }).toList();
  }

  String _csvCell(Object? value) {
    final text = '${value ?? ''}'.replaceAll('"', '""');
    return '"$text"';
  }

  Future<void> _export() async {
    final entries = _filteredEntries();
    final lines = <String>['fecha,evento,entidad,id,detalle'];
    for (final entry in entries) {
      lines.add([
        _csvCell(entry['created_at']),
        _csvCell(entry['event_type']),
        _csvCell(entry['entity_type']),
        _csvCell(entry['entity_id']),
        _csvCell(entry['details']),
      ].join(','));
    }
    final uri = await FilePicker.saveFile(
      dialogTitle: 'Exportar auditoría local',
      fileName: 'auditoria_cercano_oriente.csv',
      bytes: Uint8List.fromList(utf8.encode(lines.join('\n'))),
      type: FileType.custom,
      allowedExtensions: ['csv'],
    );
    if (uri != null && mounted) setState(() => _message = 'Auditoría exportada sin incluir contenido de fichas: ${uri.toFilePath()}');
  }

  IconData _iconFor(String event) {
    if (event.contains('backup')) return Icons.backup_outlined;
    if (event.contains('lock')) return Icons.lock_outline;
    if (event.contains('document')) return Icons.description_outlined;
    if (event == 'created') return Icons.add_circle_outline;
    if (event == 'updated') return Icons.edit_outlined;
    if (event == 'deleted') return Icons.delete_outline;
    return Icons.history;
  }

  String _labelFor(String event) {
    const labels = <String, String>{
      'dashboard_opened': 'Panel abierto',
      'session_opened': 'Sesión iniciada',
      'session_locked': 'Sesión bloqueada',
      'database_created': 'Base cifrada creada',
      'backup_created': 'Backup creado',
      'portable_backup_created': 'Backup portable creado',
      'document_created': 'Documento creado',
      'document_file_relinked': 'Archivo documental relocalizado',
      'document_status_changed': 'Estado documental cambiado',
      'created': 'Registro creado',
      'updated': 'Registro modificado',
      'deleted': 'Registro eliminado',
    };
    return labels[event] ?? event;
  }

  Widget _auditList() {
    final entries = _filteredEntries();
    if (entries.isEmpty) return const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('No hay operaciones que coincidan con el filtro.')));
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: entries.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final entry = entries[index];
        final event = entry['event_type'] as String? ?? 'operación';
        final entity = entry['entity_type'] as String? ?? '';
        final details = entry['details'] as String? ?? '';
        final date = entry['created_at'] as String? ?? '';
        return ListTile(
          leading: CircleAvatar(child: Icon(_iconFor(event))),
          title: Text(_labelFor(event)),
          subtitle: Text([if (entity.isNotEmpty) 'Entidad: $entity', if (details.isNotEmpty) details, date].join('\n')),
          isThreeLine: true,
        );
      },
    );
  }

  Widget _backupList() {
    final records = _repository.backupRecords();
    if (records.isEmpty) return const Text('Todavía no hay backups registrados.');
    return Column(children: records.map((row) {
      final path = row['path'] as String? ?? '';
      final valid = _backupStatus[path];
      final size = row['size_bytes'] as int? ?? 0;
      return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(valid == true ? Icons.verified : Icons.warning, color: valid == true ? Colors.green : Colors.orange),
        title: Text(path, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text('${(size / 1024 / 1024).toStringAsFixed(2)} MB · ${row['created_at']}\n${valid == true ? 'Backup íntegro' : 'No verificado o ausente'}'),
        trailing: IconButton(onPressed: _verifyBackups, icon: const Icon(Icons.refresh), tooltip: 'Volver a verificar'),
      );
    }).toList());
  }

  @override
  Widget build(BuildContext context) {
    final eventTypes = <String>{'Todos', ..._repository.auditLog(limit: 500).map((row) => row['event_type'] as String? ?? '')}.where((value) => value.isNotEmpty).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Auditoría local'),
        leading: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back), tooltip: 'Volver'),
        actions: [IconButton(onPressed: _export, icon: const Icon(Icons.file_download_outlined), tooltip: 'Exportar CSV filtrado')],
      ),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [TextField(controller: _queryController, decoration: const InputDecoration(prefixIcon: Icon(Icons.search), labelText: 'Buscar en la auditoría'), onChanged: (_) => setState(() {})), const SizedBox(height: 10), DropdownButtonFormField<String>(value: eventTypes.contains(_eventFilter) ? _eventFilter : 'Todos', decoration: const InputDecoration(labelText: 'Tipo de operación'), items: eventTypes.map((value) => DropdownMenuItem(value: value, child: Text(value == 'Todos' ? value : _labelFor(value)))).toList(), onChanged: (value) => setState(() => _eventFilter = value ?? 'Todos'))]))),
        const SizedBox(height: 18),
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Backups registrados', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)), const SizedBox(height: 8), const Text('La comprobación compara el tamaño y el SHA-256 del manifiesto local.'), const SizedBox(height: 8), _backupList()]))),
        const SizedBox(height: 18),
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Operaciones locales', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)), const SizedBox(height: 8), _auditList()]))),
        if (_message != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_message!, style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600))),
      ]),
    );
  }
}
