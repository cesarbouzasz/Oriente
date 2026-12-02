import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../db/encrypted_database.dart';
import '../db/orientation_repository.dart';
import '../services/portable_storage_service.dart';

class LocalLocationsSection extends StatefulWidget {
  const LocalLocationsSection({required this.database, required this.databasePath, super.key});
  final EncryptedDatabase database;
  final String databasePath;

  @override
  State<LocalLocationsSection> createState() => _LocalLocationsSectionState();
}

class _LocalLocationsSectionState extends State<LocalLocationsSection> {
  final _storage = PortableStorageService();
  late final _repository = OrientationRepository(widget.database);
  Directory? _root;
  String? _message;
  Map<String, bool> _fileStatus = {};

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    await _storage.ensureFolders();
    final root = await _storage.root();
    final status = <String, bool>{};
    for (final row in _repository.allDocumentVersions()) {
      final stored = row['file_path'] as String? ?? '';
      if (stored.isEmpty) continue;
      final file = await _storage.resolve(stored);
      status[stored] = await file.exists();
    }
    if (mounted) setState(() { _root = root; _fileStatus = status; });
  }

  Future<void> _open(String path) async {
    if (Platform.isAndroid || Platform.isIOS) {
      setState(() => _message = 'En móvil la ubicación está dentro del almacenamiento privado de la aplicación.');
      return;
    }
    try {
      if (Platform.isWindows) {
        await Process.start('explorer.exe', [path]);
      } else if (Platform.isMacOS) {
        await Process.start('open', [path]);
      } else {
        await Process.start('xdg-open', [path]);
      }
    } catch (error) {
      if (mounted) setState(() => _message = 'No se pudo abrir la carpeta: $error');
    }
  }

  Future<void> _verify(String storedPath, String expectedHash) async {
    final file = await _storage.resolve(storedPath);
    if (!await file.exists()) {
      setState(() => _message = 'Archivo no encontrado: $storedPath');
      return;
    }
    final actual = sha256.convert(await file.readAsBytes()).toString();
    setState(() => _message = actual == expectedHash ? 'Hash verificado correctamente.' : 'ADVERTENCIA: el hash del archivo no coincide con el registrado.');
  }

  Widget _linkedFileTile(MapEntry<String, bool> entry) {
    final rows = _repository.allDocumentVersions();
    final row = rows.firstWhere(
      (item) => item['file_path'] == entry.key,
      orElse: () => <String, Object?>{},
    );
    final hash = row['sha256'] as String? ?? '';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        entry.value ? Icons.check_circle : Icons.error,
        color: entry.value ? Colors.green : Colors.red,
      ),
      title: Text(entry.key, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(entry.value ? 'Archivo encontrado' : 'Archivo no encontrado'),
      trailing: entry.value && hash.isNotEmpty
          ? IconButton(
              onPressed: () => _verify(entry.key, hash),
              icon: const Icon(Icons.verified_outlined),
              tooltip: 'Verificar SHA-256',
            )
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final root = _root;
    final folders = root == null ? <String, String>{} : {
      'Base de datos': widget.databasePath,
      'Documentos': p.join(root.path, 'documentos'),
      'Fichas y fotos': p.join(root.path, 'fotos'),
      'Plantillas': p.join(root.path, 'plantillas'),
      'Exportaciones': p.join(root.path, 'exportaciones'),
      'Backups': p.join(root.path, 'backups'),
      'Temporales': p.join(root.path, 'temporales'),
    };
    return _SectionCard(title: 'Ubicaciones locales', subtitle: 'Todos los datos permanecen en el equipo o en el almacenamiento portable. Las rutas documentales se guardan de forma relativa.', child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ...folders.entries.map((entry) => ListTile(contentPadding: EdgeInsets.zero, leading: Icon(entry.key == 'Base de datos' ? Icons.lock : Icons.folder_outlined), title: Text(entry.key), subtitle: Text(entry.value, maxLines: 2, overflow: TextOverflow.ellipsis), trailing: entry.key == 'Base de datos' ? null : IconButton(onPressed: () => _open(entry.value), icon: const Icon(Icons.open_in_new), tooltip: 'Abrir carpeta'))),
      const Divider(),
      Text('Comprobación de archivos vinculados', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      if (_fileStatus.isEmpty) const Padding(padding: EdgeInsets.only(top: 8), child: Text('No hay documentos exportados con ruta registrada.')),
      ..._fileStatus.entries.map(_linkedFileTile),
      if (_message != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_message!, style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600))),
      Align(alignment: Alignment.centerLeft, child: OutlinedButton.icon(onPressed: _refresh, icon: const Icon(Icons.refresh), label: const Text('Actualizar comprobación'))),
    ]));
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.subtitle, required this.child});
  final String title;
  final String subtitle;
  final Widget child;
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)), const SizedBox(height: 4), Text(subtitle), const SizedBox(height: 14), child])));
}
