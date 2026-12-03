import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

import '../models/orientation_models.dart';

class DocumentImportService {
  TemplateReviewDraft reviewText(String text, String sourceFormat) => TemplateReviewDraft(fields: _proposals(text), sourceFormat: sourceFormat, sourceText: text, templateFormat: 'ficha_alumno');

  Future<List<List<String>>> spreadsheetRows(Uint8List bytes, String fileName) async {
    final extension = fileName.split('.').last.toLowerCase();
    if (extension == 'csv') {
      return utf8.decode(bytes, allowMalformed: true).split(RegExp(r'\r?\n')).where((line) => line.trim().isNotEmpty).map((line) => line.split(',').map((cell) => cell.trim()).toList()).toList();
    }
    if (extension == 'ods') {
      final archive = ZipDecoder().decodeBytes(bytes);
      final content = archive.files.where((item) => item.name == 'content.xml').firstOrNull;
      if (content == null) throw FormatException('El archivo ODS no contiene content.xml.');
      final document = XmlDocument.parse(utf8.decode(content.content as List<int>, allowMalformed: true));
      return document.descendants.whereType<XmlElement>().where((node) => node.name.local == 'table-row').map((row) => row.children.whereType<XmlElement>().where((node) => node.name.local == 'table-cell').map((cell) => cell.descendants.whereType<XmlText>().map((text) => text.value.trim()).where((value) => value.isNotEmpty).join(' ')).toList()).where((row) => row.isNotEmpty).toList();
    }
    if (extension != 'xlsx') throw UnsupportedError('La vista de hoja integrada admite XLSX, ODS y CSV.');
    final archive = ZipDecoder().decodeBytes(bytes);
    final sharedFile = archive.files.where((item) => item.name == 'xl/sharedStrings.xml').firstOrNull;
    final shared = sharedFile == null ? <String>[] : XmlDocument.parse(utf8.decode(sharedFile.content as List<int>, allowMalformed: true)).descendants.whereType<XmlElement>().where((node) => node.name.local == 'si').map((node) => node.descendants.whereType<XmlText>().map((text) => text.value).join()).toList();
    final result = <List<String>>[];
    for (final sheetFile in archive.files.where((item) => item.name.startsWith('xl/worksheets/') && item.name.endsWith('.xml'))) {
      final document = XmlDocument.parse(utf8.decode(sheetFile.content as List<int>, allowMalformed: true));
      for (final row in document.descendants.whereType<XmlElement>().where((node) => node.name.local == 'row')) {
        final cells = row.children.whereType<XmlElement>().where((node) => node.name.local == 'c').map((cell) {
          final type = cell.getAttribute('t');
          final inline = cell.descendants.whereType<XmlElement>().where((node) => node.name.local == 't').firstOrNull?.innerText ?? '';
          final value = cell.descendants.whereType<XmlElement>().where((node) => node.name.local == 'v').firstOrNull?.innerText ?? '';
          if (type == 's' && int.tryParse(value) != null && int.parse(value) < shared.length) return shared[int.parse(value)];
          return inline.isNotEmpty ? inline : value;
        }).toList();
        if (cells.isNotEmpty) result.add(cells);
      }
    }
    return result;
  }

  Future<TemplateReviewDraft> extract(Uint8List bytes, String fileName) async {
    final extension = fileName.split('.').last.toLowerCase();
    String text;
    switch (extension) {
      case 'docx':
        text = _xmlText(_archiveText(bytes, 'word/document.xml'));
        break;
      case 'odt':
        text = _xmlText(_archiveText(bytes, 'content.xml'));
        break;
      case 'xlsx':
        text = _xlsxText(bytes);
        break;
      case 'ods':
        text = (await spreadsheetRows(bytes, fileName)).expand((row) => row).join(' | ');
        break;
      case 'txt':
      case 'md':
      case 'csv':
        text = utf8.decode(bytes, allowMalformed: true);
        break;
      case 'pdf':
        final document = PdfDocument(inputBytes: bytes);
        try {
          text = PdfTextExtractor(document).extractText();
        } finally {
          document.dispose();
        }
        if (text.trim().isEmpty) throw UnsupportedError('El PDF no contiene texto extraíble. Si es un escaneo, revisa sus datos manualmente o utiliza OCR externo sin enviar datos sensibles.');
        break;
      default:
        throw UnsupportedError('Formato .$extension no compatible. Usa DOCX, ODT, XLSX, ODS, PDF, TXT, MD o CSV.');
    }
    return TemplateReviewDraft(fields: _proposals(text), sourceFormat: extension, sourceText: text, templateFormat: 'ficha_alumno');
  }

  String _archiveText(Uint8List bytes, String name) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final file = archive.files.where((item) => item.name == name).firstOrNull;
    if (file == null) throw FormatException('El archivo no contiene $name.');
    return utf8.decode(file.content as List<int>, allowMalformed: true);
  }

  String _xmlText(String source) {
    final document = XmlDocument.parse(source);
    return document.descendants.whereType<XmlText>().map((node) => node.value.trim()).where((value) => value.isNotEmpty).join(' ');
  }

  String _xlsxText(Uint8List bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final sharedFile = archive.files.where((item) => item.name == 'xl/sharedStrings.xml').firstOrNull;
    final shared = sharedFile == null ? <String>[] : XmlDocument.parse(utf8.decode(sharedFile.content as List<int>, allowMalformed: true)).descendants.whereType<XmlElement>().where((node) => node.name.local == 'si').map((node) => node.descendants.whereType<XmlText>().map((text) => text.value).join()).toList();
    final rows = archive.files.where((item) => item.name.startsWith('xl/worksheets/') && item.name.endsWith('.xml'));
    final values = <String>[];
    for (final rowFile in rows) {
      final document = XmlDocument.parse(utf8.decode(rowFile.content as List<int>, allowMalformed: true));
      for (final cell in document.descendants.whereType<XmlElement>().where((node) => node.name.local == 'c')) {
        final type = cell.getAttribute('t');
        final value = cell.descendants.whereType<XmlElement>().where((node) => node.name.local == 'v').firstOrNull?.innerText ?? '';
        final inline = cell.descendants.whereType<XmlElement>().where((node) => node.name.local == 't').firstOrNull?.innerText ?? '';
        if (value.isEmpty && inline.isEmpty) continue;
        values.add(type == 's' && int.tryParse(value) != null && int.parse(value) < shared.length ? shared[int.parse(value)] : (inline.isNotEmpty ? inline : value));
      }
    }
    return values.join(' | ');
  }

  List<TemplateFieldProposal> _proposals(String text) {
    final normalized = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    String find(List<String> labels) {
      for (final label in labels) {
        final match = RegExp('${RegExp.escape(label)}\\s*[:\\-]?\\s*([^|;\\n]+)', caseSensitive: false).firstMatch(text);
        if (match != null) return match.group(1)!.trim();
      }
      return '';
    }
    final candidates = <Map<String, Object>>[
      {'key': 'name', 'label': 'Nombre y apellidos', 'value': find(['nombre y apellidos', 'nombre completo', 'alumno', 'alumna', 'nombre'])},
      {'key': 'birthDate', 'label': 'Fecha de nacimiento', 'value': find(['fecha de nacimiento', 'nacimiento'])},
      {'key': 'course', 'label': 'Curso / grupo', 'value': find(['curso', 'etapa', 'grupo'])},
      {'key': 'guardians', 'label': 'Tutores legales', 'value': find(['tutores legales', 'familia', 'padre', 'madre'])},
      {'key': 'needs', 'label': 'Necesidades o motivo de atención', 'value': find(['necesidades', 'diagnóstico', 'motivo'])},
      {'key': 'notes', 'label': 'Texto del orientador', 'value': find(['observaciones', 'valoración', 'notas', 'conclusiones'])},
    ];
    return candidates.map((item) => TemplateFieldProposal(key: item['key']! as String, label: item['label']! as String, value: (item['value']! as String).isEmpty ? normalized : item['value']! as String, confidence: (item['value']! as String).isEmpty ? .35 : .88, origin: 'Detectado en el documento')).toList();
  }
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
