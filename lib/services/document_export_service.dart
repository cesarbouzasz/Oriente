import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';

import '../models/orientation_models.dart';

class DocumentExportService {
  Future<Uri?> exportStudentDocx(Student student) => _save('ficha_${_safe(student.name)}.docx', _docx(student));
  Future<Uri?> exportStudentOdt(Student student) => _save('ficha_${_safe(student.name)}.odt', _odt(student));
  Future<Uri?> exportStudentXlsx(Student student) => _save('ficha_${_safe(student.name)}.xlsx', _xlsx(student));
  Future<Uri?> exportStudentOds(Student student) => _save('ficha_${_safe(student.name)}.ods', _ods(student));
  Future<Uri?> exportStudentCsv(Student student) => _save('ficha_${_safe(student.name)}.csv', _csv(student));

  Uint8List _docx(Student student) {
    final archive = Archive();
    archive.addFile(_file('[Content_Types].xml', '''<?xml version="1.0" encoding="UTF-8"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>'''));
    archive.addFile(_file('_rels/.rels', '''<?xml version="1.0" encoding="UTF-8"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>'''));
    archive.addFile(_file('word/document.xml', _wordDocument(student)));
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  String _wordDocument(Student student) {
    final values = <String>[
      'Ficha de alumno',
      'ID persona: ${student.id}',
      'Nombre: ${student.name}',
      'Curso / grupo: ${student.course}',
      'Fecha de nacimiento: ${student.birthDate}',
      'Observaciones: ${student.notes}',
    ];
    final body = values.map((value) => '<w:p><w:r><w:t xml:space="preserve">${_xml(value)}</w:t></w:r></w:p>').join();
    return '<?xml version="1.0" encoding="UTF-8"?><w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>$body<w:sectPr/></w:body></w:document>';
  }

  Uint8List _odt(Student student) {
    final archive = Archive();
    final values = <String>[
      'Ficha de alumno',
      'ID persona: ${student.id}',
      'Nombre: ${student.name}',
      'Curso / grupo: ${student.course}',
      'Fecha de nacimiento: ${student.birthDate}',
      'Observaciones: ${student.notes}',
    ];
    final paragraphs = values.map((value) => '<text:p>${_xml(value)}</text:p>').join();
    archive.addFile(_file('mimetype', 'application/vnd.oasis.opendocument.text'));
    archive.addFile(_file('content.xml', '<?xml version="1.0" encoding="UTF-8"?><office:document-content xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0"><office:body><office:text>$paragraphs</office:text></office:body></office:document-content>'));
    archive.addFile(_file('META-INF/manifest.xml', '<?xml version="1.0" encoding="UTF-8"?><manifest:manifest xmlns:manifest="urn:oasis:names:tc:opendocument:xmlns:manifest:1.0"><manifest:file-entry manifest:full-path="/" manifest:media-type="application/vnd.oasis.opendocument.text"/><manifest:file-entry manifest:full-path="content.xml" manifest:media-type="text/xml"/></manifest:manifest>'));
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  Uint8List _xlsx(Student student) {
    final archive = Archive();
    archive.addFile(_file('[Content_Types].xml', '<?xml version="1.0" encoding="UTF-8"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/></Types>'));
    archive.addFile(_file('_rels/.rels', '<?xml version="1.0" encoding="UTF-8"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>'));
    archive.addFile(_file('xl/workbook.xml', '<?xml version="1.0" encoding="UTF-8"?><workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets><sheet name="Ficha" sheetId="1" r:id="rId1"/></sheets></workbook>'));
    archive.addFile(_file('xl/_rels/workbook.xml.rels', '<?xml version="1.0" encoding="UTF-8"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/></Relationships>'));
    final rows = <List<String>>[
      ['ID persona', student.id],
      ['Nombre', student.name],
      ['Curso / grupo', student.course],
      ['Fecha de nacimiento', student.birthDate],
      ['Observaciones', student.notes],
    ];
    final sheetRows = rows.asMap().entries.map((entry) {
      final row = entry.key + 1;
      return '<row r="$row"><c r="A$row" t="inlineStr"><is><t>${_xml(entry.value[0])}</t></is></c><c r="B$row" t="inlineStr"><is><t>${_xml(entry.value[1])}</t></is></c></row>';
    }).join();
    archive.addFile(_file('xl/worksheets/sheet1.xml', '<?xml version="1.0" encoding="UTF-8"?><worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData>$sheetRows</sheetData></worksheet>'));
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  Uint8List _ods(Student student) {
    final archive = Archive();
    final rows = _rows(student).map((row) => '<table:table-row><table:table-cell office:value-type="string"><text:p>${_xml(row[0])}</text:p></table:table-cell><table:table-cell office:value-type="string"><text:p>${_xml(row[1])}</text:p></table:table-cell></table:table-row>').join();
    archive.addFile(_file('mimetype', 'application/vnd.oasis.opendocument.spreadsheet'));
    archive.addFile(_file('content.xml', '<?xml version="1.0" encoding="UTF-8"?><office:document-content xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" xmlns:table="urn:oasis:names:tc:opendocument:xmlns:table:1.0" xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0"><office:body><office:spreadsheet><table:table table:name="Ficha"><table:table-row><table:table-cell office:value-type="string"><text:p>Campo</text:p></table:table-cell><table:table-cell office:value-type="string"><text:p>Valor</text:p></table:table-cell></table:table-row>$rows</table:table></office:spreadsheet></office:body></office:document-content>'));
    archive.addFile(_file('META-INF/manifest.xml', '<?xml version="1.0" encoding="UTF-8"?><manifest:manifest xmlns:manifest="urn:oasis:names:tc:opendocument:xmlns:manifest:1.0"><manifest:file-entry manifest:full-path="/" manifest:media-type="application/vnd.oasis.opendocument.spreadsheet"/><manifest:file-entry manifest:full-path="content.xml" manifest:media-type="text/xml"/></manifest:manifest>'));
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  Uint8List _csv(Student student) {
    final content = <String>['Campo,Valor', ..._rows(student).map((row) => '${_csvValue(row[0])},${_csvValue(row[1])}')].join('\r\n');
    return Uint8List.fromList(utf8.encode('\uFEFF$content\r\n'));
  }

  List<List<String>> _rows(Student student) => [
        ['ID persona', student.id],
        ['Nombre', student.name],
        ['Curso / grupo', student.course],
        ['Fecha de nacimiento', student.birthDate],
        ['Observaciones', student.notes],
      ];

  String _csvValue(String value) => '"${value.replaceAll('"', '""')}"';

  ArchiveFile _file(String name, String value) {
    final bytes = Uint8List.fromList(utf8.encode(value));
    return ArchiveFile(name, bytes.length, bytes);
  }

  Future<Uri?> _save(String name, Uint8List bytes) => FilePicker.saveFile(fileName: name, bytes: bytes);
  String _xml(String value) => value.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;').replaceAll("'", '&apos;');
  String _safe(String value) => value.trim().replaceAll(RegExp(r'[^a-zA-Z0-9áéíóúÁÉÍÓÚñÑ_-]+'), '_').toLowerCase();
}
