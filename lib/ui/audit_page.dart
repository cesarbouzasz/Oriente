import 'package:flutter/material.dart';

import '../db/encrypted_database.dart';
import '../db/orientation_repository.dart';

class AuditPage extends StatelessWidget {
  const AuditPage({required this.database, super.key});

  final EncryptedDatabase database;

  @override
  Widget build(BuildContext context) {
    final entries = OrientationRepository(database).auditLog(limit: 300);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Auditoría local'),
        leading: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back), tooltip: 'Volver'),
      ),
      body: entries.isEmpty
          ? const Center(child: Text('Todavía no hay operaciones registradas.'))
          : ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: entries.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final entry = entries[index];
                final date = entry['created_at'] as String? ?? '';
                final event = entry['event_type'] as String? ?? 'operación';
                final entity = entry['entity_type'] as String? ?? '';
                final details = entry['details'] as String? ?? '';
                return ListTile(
                  leading: CircleAvatar(child: Icon(_iconFor(event))),
                  title: Text(_labelFor(event)),
                  subtitle: Text([if (entity.isNotEmpty) 'Entidad: $entity', if (details.isNotEmpty) details, date].join('\n')),
                  isThreeLine: true,
                );
              },
            ),
    );
  }

  static IconData _iconFor(String event) {
    if (event.contains('backup')) return Icons.backup_outlined;
    if (event.contains('lock')) return Icons.lock_outline;
    if (event.contains('document')) return Icons.description_outlined;
    if (event.contains('session')) return Icons.login_outlined;
    return Icons.history;
  }

  static String _labelFor(String event) {
    const labels = <String, String>{
      'dashboard_opened': 'Panel abierto',
      'session_opened': 'Sesión iniciada',
      'session_locked': 'Sesión bloqueada',
      'database_created': 'Base cifrada creada',
      'backup_created': 'Backup creado',
      'portable_backup_created': 'Backup portable creado',
      'document_created': 'Documento creado',
      'document_status_changed': 'Estado documental cambiado',
    };
    return labels[event] ?? event;
  }
}
