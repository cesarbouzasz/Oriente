import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

import '../db/encrypted_database.dart';
import '../db/orientation_repository.dart';
import '../services/document_import_service.dart';
import '../services/portable_storage_service.dart';

class LocalDocumentViewerPage extends StatefulWidget {
  const LocalDocumentViewerPage({required this.row, required this.database, super.key});
  final Map<String, Object?> row;
  final EncryptedDatabase database;

  @override
  State<LocalDocumentViewerPage> createState() => _LocalDocumentViewerPageState();
}

class _LocalDocumentViewerPageState extends State<LocalDocumentViewerPage> {
  final _storage = PortableStorageService();
  final _importer = DocumentImportService();
  late final _repository = OrientationRepository(widget.database);
  File? _file;
  String? _error;
  String? _hash;
  String? _text;
  List<List<String>> _sheetRows = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _extension(String path) => path.split('.').last.toLowerCase();

  Future<void> _load() async {
    final stored = widget.row['file_path'] as String? ?? '';
    if (stored.isEmpty) {
      if (mounted) setState(() { _loading = false; _error = 'Esta versión no tiene un archivo vinculado.'; });
      return;
    }
    final file = await _storage.resolve(stored);
    if (!await file.exists()) {
      if (mounted) setState(() { _loading = false; _error = 'Archivo no encontrado: $stored'; });
      return;
    }
    try {
      final bytes = await file.readAsBytes();
      final hash = sha256.convert(bytes).toString();
      final expected = widget.row['sha256'] as String? ?? '';
      final extension = _extension(file.path);
      String? text;
      var sheetRows = <List<String>>[];
      const textExtensions = {'txt', 'md', 'markdown', 'json', 'xml'};
      if (textExtensions.contains(extension)) {
        text = utf8.decode(bytes, allowMalformed: true);
      } else if ({'csv', 'tsv', 'xlsx', 'ods'}.contains(extension)) {
        sheetRows = await _importer.spreadsheetRows(Uint8List.fromList(bytes), file.path);
      }
      if (!mounted) return;
      setState(() {
        _loading = false;
        _file = file;
        _hash = hash;
        _text = text;
        _sheetRows = sheetRows;
        _error = expected.isNotEmpty && expected != hash ? 'ADVERTENCIA: el hash no coincide con el registrado.' : null;
      });
    } catch (error) {
      if (mounted) setState(() { _loading = false; _error = 'No se pudo leer el archivo: $error'; });
    }
  }

  Future<void> _relinkFile() async {
    final selected = await FilePicker.pickFiles(type: FileType.any);
    if (selected == null || selected.isEmpty || selected.single.path == null) return;
    try {
      final picked = selected.single;
      final copied = await _storage.copyInto(picked.path!, 'documentos', fileName: picked.name);
      final relative = await _storage.relativePath(copied.path);
      final bytes = await copied.readAsBytes();
      final newHash = sha256.convert(bytes).toString();
      _repository.updateDocumentFile(id: widget.row['id'] as String, path: relative, sha256: newHash);
      widget.row['file_path'] = relative;
      widget.row['sha256'] = newHash;
      if (mounted) {
        setState(() { _error = null; _loading = true; });
        await _load();
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Archivo vinculado, copiado a documentos y hash actualizado.')));
      }
    } catch (error) {
      if (mounted) setState(() => _error = 'No se pudo localizar o restaurar el archivo: $error');
    }
  }

  Future<void> _openExternal() async {
    final file = _file;
    if (file == null) return;
    try {
      if (Platform.isWindows) {
        await Process.start('explorer.exe', [file.path]);
      } else if (Platform.isMacOS) {
        await Process.start('open', [file.path]);
      } else if (Platform.isLinux) {
        await Process.start('xdg-open', [file.path]);
      } else {
        setState(() => _error = 'La apertura externa depende del selector de documentos de Android.');
      }
    } catch (error) {
      setState(() => _error = 'No se pudo abrir externamente: $error');
    }
  }

  Widget _missingView() => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 56, color: Colors.red),
              const SizedBox(height: 12),
              Text(_error ?? 'No se puede abrir el archivo.', textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton.icon(onPressed: _relinkFile, icon: const Icon(Icons.find_in_page), label: const Text('Localizar o restaurar archivo')),
              TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('Reintentar')),
            ],
          ),
        ),
      );

  Widget _sheetPreview() {
    if (_sheetRows.isEmpty) return const Text('La hoja no contiene filas legibles.');
    final columns = _sheetRows.map((row) => row.length).fold<int>(0, (max, length) => length > max ? length : max);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columns: List.generate(columns, (index) => DataColumn(label: Text('Columna ${index + 1}'))),
        rows: _sheetRows.map((row) => DataRow(cells: List.generate(columns, (index) => DataCell(Text(index < row.length ? row[index] : ''))))).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final file = _file;
    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (file == null) {
      body = _missingView();
    } else {
      final extension = _extension(file.path);
      final header = Card(child: ListTile(leading: const Icon(Icons.description), title: Text(file.path), subtitle: Text(_error ?? 'Archivo encontrado y hash verificado.'), trailing: Icon(_error == null ? Icons.verified : Icons.warning, color: _error == null ? Colors.green : Colors.orange)));
      if (extension == 'pdf') {
        body = Column(children: [header, Expanded(child: SfPdfViewer.file(file))]);
      } else {
        final content = <Widget>[header];
        if ({'png', 'jpg', 'jpeg', 'gif', 'bmp', 'webp'}.contains(extension)) {
          content.add(ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.file(file, fit: BoxFit.contain, errorBuilder: (_, error, __) => Text('No se pudo mostrar la imagen: $error'))));
        } else if (_sheetRows.isNotEmpty || {'csv', 'tsv', 'xlsx', 'ods'}.contains(extension)) {
          content.add(_sheetPreview());
        } else if (_text != null) {
          content.add(SelectableText(_text!, style: const TextStyle(fontFamily: 'monospace')));
        } else {
          content.add(const Card(child: Padding(padding: EdgeInsets.all(20), child: Text('Este formato se ha verificado localmente. DOCX y otros formatos binarios pueden abrirse con la aplicación instalada mediante el botón superior.'))));
        }
        if (_hash != null) content.add(Padding(padding: const EdgeInsets.only(top: 16), child: SelectableText('SHA-256 calculado:\n$_hash')));
        body = ListView(padding: const EdgeInsets.all(20), children: content);
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.row['title'] as String? ?? 'Documento'),
        actions: [
          IconButton(onPressed: _relinkFile, icon: const Icon(Icons.find_replace), tooltip: 'Localizar o cambiar archivo'),
          IconButton(onPressed: _openExternal, icon: const Icon(Icons.open_in_new), tooltip: 'Abrir con la aplicación del sistema'),
        ],
      ),
      body: body,
    );
  }
}
