import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'educational_template_catalog.dart';

class EducationalTemplateExportService {
  Future<Uri?> exportPdf({required EducationalTemplate template, required Map<String, String> values}) async {
    final document = pw.Document();
    final rows = _rows(template, values);
    document.addPage(pw.MultiPage(margin: const pw.EdgeInsets.all(36), header: (_) => pw.Text('Documento educativo · ${template.community}', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)), footer: (context) => pw.Align(alignment: pw.Alignment.centerRight, child: pw.Text('Página ${context.pageNumber}', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700))), build: (_) => [
      pw.Text(template.title, style: pw.TextStyle(fontSize: 21, fontWeight: pw.FontWeight.bold, color: PdfColors.teal900)),
      pw.SizedBox(height: 8),
      pw.Text('Comunidad Autónoma: ${template.community}'),
      pw.Text('Tipo de documento: ${template.category}'),
      pw.SizedBox(height: 12),
      pw.Container(padding: const pw.EdgeInsets.all(8), color: PdfColors.amber100, child: pw.Text('CONFIDENCIAL. Esquema de trabajo local. Verificar el modelo oficial vigente y todos los datos antes de emitir o firmar.', style: const pw.TextStyle(fontSize: 9))),
      pw.SizedBox(height: 18),
      ...rows.expand((row) => [pw.Text(row.key, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.teal800)), pw.SizedBox(height: 3), pw.Container(width: double.infinity, padding: const pw.EdgeInsets.all(8), margin: const pw.EdgeInsets.only(bottom: 12), decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey300)), child: pw.Text(row.value.isEmpty ? 'Sin cubrir' : row.value))]),
    ]));
    return _save('${_safe(template.category)}_${_safe(template.community)}.pdf', await document.save());
  }

  Future<Uri?> exportDocx({required EducationalTemplate template, required Map<String, String> values}) => _save('${_safe(template.category)}_${_safe(template.community)}.docx', _docx(template, values));
  Future<Uri?> exportOdt({required EducationalTemplate template, required Map<String, String> values}) => _save('${_safe(template.category)}_${_safe(template.community)}.odt', _odt(template, values));
  Future<Uri?> exportXlsx({required EducationalTemplate template, required Map<String, String> values}) => _save('${_safe(template.category)}_${_safe(template.community)}.xlsx', _xlsx(template, values));
  Future<Uri?> exportOds({required EducationalTemplate template, required Map<String, String> values}) => _save('${_safe(template.category)}_${_safe(template.community)}.ods', _ods(template, values));
  Future<Uri?> exportCsv({required EducationalTemplate template, required Map<String, String> values}) => _save('${_safe(template.category)}_${_safe(template.community)}.csv', _csv(template, values));

  Future<Uint8List> buildBytes({required String format, required EducationalTemplate template, required Map<String, String> values}) async {
    switch (format) {
      case 'pdf':
        final document = pw.Document();
        final rows = _rows(template, values);
        document.addPage(pw.MultiPage(margin: const pw.EdgeInsets.all(36), header: (_) => pw.Text('Documento educativo · ${template.community}', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)), footer: (context) => pw.Align(alignment: pw.Alignment.centerRight, child: pw.Text('Página ${context.pageNumber}', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700))), build: (_) => [
          pw.Text(template.title, style: pw.TextStyle(fontSize: 21, fontWeight: pw.FontWeight.bold, color: PdfColors.teal900)),
          pw.SizedBox(height: 8),
          pw.Text('Comunidad Autónoma: ${template.community}'),
          pw.Text('Tipo de documento: ${template.category}'),
          pw.SizedBox(height: 12),
          pw.Container(padding: const pw.EdgeInsets.all(8), color: PdfColors.amber100, child: pw.Text('CONFIDENCIAL. Esquema de trabajo local. Verificar el modelo oficial vigente y todos los datos antes de emitir o firmar.', style: const pw.TextStyle(fontSize: 9))),
          pw.SizedBox(height: 18),
          ...rows.expand((row) => [pw.Text(row.key, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.teal800)), pw.SizedBox(height: 3), pw.Container(width: double.infinity, padding: const pw.EdgeInsets.all(8), margin: const pw.EdgeInsets.only(bottom: 12), decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey300)), child: pw.Text(row.value.isEmpty ? 'Sin cubrir' : row.value))]),
        ]));
        return document.save();
      case 'docx': return _docx(template, values);
      case 'odt': return _odt(template, values);
      case 'xlsx': return _xlsx(template, values);
      case 'ods': return _ods(template, values);
      default: return _csv(template, values);
    }
  }

  List<MapEntry<String, String>> _rows(EducationalTemplate template, Map<String, String> values) => [
        MapEntry('Título', template.title),
        MapEntry('Comunidad Autónoma', template.community),
        MapEntry('Tipo de documento', template.category),
        ...template.fields.map((field) => MapEntry(field.label, values[field.key] ?? '')),
        const MapEntry('Aviso de confidencialidad', 'Contiene datos personales y psicopedagógicos sensibles. Conservar localmente y proteger el archivo.'),
        const MapEntry('Verificación', 'Revisar el modelo oficial vigente, los datos y las firmas antes de emitir.'),
      ];

  Uint8List _docx(EducationalTemplate template, Map<String, String> values) {
    final archive = Archive();
    archive.addFile(_file('[Content_Types].xml', '<?xml version="1.0" encoding="UTF-8"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>'));
    archive.addFile(_file('_rels/.rels', '<?xml version="1.0" encoding="UTF-8"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>'));
    final body = _rows(template, values).map((row) => '<w:p><w:r><w:t xml:space="preserve">${_xml('${row.key}: ${row.value.isEmpty ? 'Sin cubrir' : row.value}')}</w:t></w:r></w:p>').join();
    archive.addFile(_file('word/document.xml', '<?xml version="1.0" encoding="UTF-8"?><w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>$body<w:sectPr/></w:body></w:document>'));
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  Uint8List _odt(EducationalTemplate template, Map<String, String> values) {
    final archive = Archive();
    final paragraphs = _rows(template, values).map((row) => '<text:p>${_xml('${row.key}: ${row.value.isEmpty ? 'Sin cubrir' : row.value}')}</text:p>').join();
    archive.addFile(_file('mimetype', 'application/vnd.oasis.opendocument.text'));
    archive.addFile(_file('content.xml', '<?xml version="1.0" encoding="UTF-8"?><office:document-content xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0"><office:body><office:text>$paragraphs</office:text></office:body></office:document-content>'));
    archive.addFile(_file('META-INF/manifest.xml', '<?xml version="1.0" encoding="UTF-8"?><manifest:manifest xmlns:manifest="urn:oasis:names:tc:opendocument:xmlns:manifest:1.0"><manifest:file-entry manifest:full-path="/" manifest:media-type="application/vnd.oasis.opendocument.text"/><manifest:file-entry manifest:full-path="content.xml" manifest:media-type="text/xml"/></manifest:manifest>'));
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  Uint8List _xlsx(EducationalTemplate template, Map<String, String> values) {
    final archive = Archive();
    archive.addFile(_file('[Content_Types].xml', '<?xml version="1.0" encoding="UTF-8"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/></Types>'));
    archive.addFile(_file('_rels/.rels', '<?xml version="1.0" encoding="UTF-8"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>'));
    archive.addFile(_file('xl/workbook.xml', '<?xml version="1.0" encoding="UTF-8"?><workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets><sheet name="Plantilla" sheetId="1" r:id="rId1"/></sheets></workbook>'));
    archive.addFile(_file('xl/_rels/workbook.xml.rels', '<?xml version="1.0" encoding="UTF-8"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/></Relationships>'));
    final rows = _rows(template, values).asMap().entries.map((entry) => '<row r="${entry.key + 1}"><c r="A${entry.key + 1}" t="inlineStr"><is><t>${_xml(entry.value.key)}</t></is></c><c r="B${entry.key + 1}" t="inlineStr"><is><t>${_xml(entry.value.value)}</t></is></c></row>').join();
    archive.addFile(_file('xl/worksheets/sheet1.xml', '<?xml version="1.0" encoding="UTF-8"?><worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData>$rows</sheetData></worksheet>'));
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  Uint8List _ods(EducationalTemplate template, Map<String, String> values) {
    final archive = Archive();
    final rows = _rows(template, values).map((row) => '<table:table-row><table:table-cell office:value-type="string"><text:p>${_xml(row.key)}</text:p></table:table-cell><table:table-cell office:value-type="string"><text:p>${_xml(row.value)}</text:p></table:table-cell></table:table-row>').join();
    archive.addFile(_file('mimetype', 'application/vnd.oasis.opendocument.spreadsheet'));
    archive.addFile(_file('content.xml', '<?xml version="1.0" encoding="UTF-8"?><office:document-content xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" xmlns:table="urn:oasis:names:tc:opendocument:xmlns:table:1.0" xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0"><office:body><office:spreadsheet><table:table table:name="Plantilla"><table:table-row><table:table-cell office:value-type="string"><text:p>Campo</text:p></table:table-cell><table:table-cell office:value-type="string"><text:p>Valor</text:p></table:table-cell></table:table-row>$rows</table:table></office:spreadsheet></office:body></office:document-content>'));
    archive.addFile(_file('META-INF/manifest.xml', '<?xml version="1.0" encoding="UTF-8"?><manifest:manifest xmlns:manifest="urn:oasis:names:tc:opendocument:xmlns:manifest:1.0"><manifest:file-entry manifest:full-path="/" manifest:media-type="application/vnd.oasis.opendocument.spreadsheet"/><manifest:file-entry manifest:full-path="content.xml" manifest:media-type="text/xml"/></manifest:manifest>'));
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  Uint8List _csv(EducationalTemplate template, Map<String, String> values) {
    final lines = <String>['Campo,Valor'];
    for (final row in _rows(template, values)) {
      lines.add('${_csvValue(row.key)},${_csvValue(row.value)}');
    }
    final content = '${lines.join('\r\n')}\r\n';
    return Uint8List.fromList(utf8.encode('\uFEFF$content'));
  }
  ArchiveFile _file(String name, String value) { final bytes = Uint8List.fromList(utf8.encode(value)); return ArchiveFile(name, bytes.length, bytes); }
  Future<Uri?> _save(String name, Uint8List bytes) => FilePicker.saveFile(fileName: name, bytes: bytes);
  String _xml(String value) => value.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;').replaceAll("'", '&apos;');
  String _csvValue(String value) => '"${value.replaceAll('"', '""')}"';
  String _safe(String value) => value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9áéíóúÁÉÍÓÚñÑ_-]+'), '_');
}
