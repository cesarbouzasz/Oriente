import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';

import '../services/portable_storage_service.dart';

class LocalDocumentViewerPage extends StatefulWidget {
  const LocalDocumentViewerPage({required this.row, super.key});
  final Map<String, Object?> row;
  @override
  State<LocalDocumentViewerPage> createState() => _LocalDocumentViewerPageState();
}

class _LocalDocumentViewerPageState extends State<LocalDocumentViewerPage> {
  final _storage = PortableStorageService();
  File? _file;
  String? _error;
  String? _hash;
  String? _text;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final stored = widget.row['file_path'] as String? ?? '';
    if (stored.isEmpty) { setState(() => _error = 'Esta versión no tiene un archivo vinculado.'); return; }
    final file = await _storage.resolve(stored);
    if (!await file.exists()) { setState(() => _error = 'Archivo no encontrado: $stored'); return; }
    try {
      final bytes = await file.readAsBytes();
      final hash = sha256.convert(bytes).toString();
      final expected = widget.row['sha256'] as String? ?? '';
      final ext = file.path.split('.').last.toLowerCase();
      String? text;
      if ({'txt', 'md', 'markdown', 'csv', 'tsv', 'json', 'xml'}.contains(ext)) text = utf8.decode(bytes, allowMalformed: true);
      setState(() { _file = file; _hash = hash; _text = text; _error = expected.isNotEmpty && expected != hash ? 'ADVERTENCIA: el hash no coincide con el registrado.' : null; });
    } catch (error) { setState(() => _error = 'No se pudo leer el archivo: $error'); }
  }

  Future<void> _openExternal() async {
    final file = _file; if (file == null) return;
    try {
      if (Platform.isWindows) await Process.start('explorer.exe', [file.path]);
      else if (Platform.isMacOS) await Process.start('open', [file.path]);
      else if (Platform.isLinux) await Process.start('xdg-open', [file.path]);
      else setState(() => _error = 'La apertura externa depende del selector de documentos de Android.');
    } catch (error) { setState(() => _error = 'No se pudo abrir externamente: $error'); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: Text(widget.row['title'] as String? ?? 'Documento'), actions: [IconButton(onPressed: _openExternal, icon: const Icon(Icons.open_in_new), tooltip: 'Abrir con la aplicación del sistema')]), body: _error != null && _file == null ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.error_outline, size: 56, color: Colors.red), const SizedBox(height: 12), Text(_error!, textAlign: TextAlign.center), const SizedBox(height: 16), OutlinedButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('Reintentar'))])) : _file == null ? const Center(child: CircularProgressIndicator()) : ListView(padding: const EdgeInsets.all(20), children: [Card(child: ListTile(leading: const Icon(Icons.description), title: Text(_file!.path), subtitle: Text(_error ?? 'Archivo encontrado y hash verificado.'), trailing: Icon(_error == null ? Icons.verified : Icons.warning, color: _error == null ? Colors.green : Colors.orange))), if (_text != null) SelectableText(_text!, style: const TextStyle(fontFamily: 'monospace')) else Card(child: Padding(padding: const EdgeInsets.all(20), child: Text('Previsualización integrada disponible para texto, Markdown, CSV y JSON. Para PDF, imágenes, DOCX, XLSX y ODS se conserva la verificación local y puedes abrir el archivo con la aplicación instalada mediante el botón superior.'))), if (_hash != null) Padding(padding: const EdgeInsets.only(top: 16), child: SelectableText('SHA-256 calculado:\n$_hash'))]);
}
