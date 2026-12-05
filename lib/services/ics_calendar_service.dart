import 'dart:convert';

import '../models/orientation_models.dart';

class IcsImportResult {
  const IcsImportResult(this.events, this.duplicates);
  final List<OrientationAppointment> events;
  final List<OrientationAppointment> duplicates;
}

class IcsCalendarService {
  List<int> exportEvents(List<OrientationAppointment> events) {
    final lines = <String>['BEGIN:VCALENDAR', 'VERSION:2.0', 'PRODID:-//Cercano Oriente//ES'];
    for (final event in events) {
      final links = [if (event.studentName.isNotEmpty) 'Alumno: ${event.studentName}', if (event.professionalName.isNotEmpty) 'Profesional: ${event.professionalName}', if (event.centerName.isNotEmpty) 'Centro: ${event.centerName}', if (event.groupName.isNotEmpty) 'Grupo: ${event.groupName}', if (event.resource.isNotEmpty) 'Recurso: ${event.resource}'];
      final description = [if (event.notes.isNotEmpty) event.notes, ...links].join('\n');
      lines.addAll(['BEGIN:VEVENT', 'UID:${event.id}', 'DTSTART:${_format(event.date)}', if (event.end != null) 'DTEND:${_format(event.end!)}', 'SUMMARY:${_escape(event.title)}', 'DESCRIPTION:${_escape(description)}', 'END:VEVENT']);
    }
    lines.add('END:VCALENDAR');
    return utf8.encode(lines.join('\r\n'));
  }

  IcsImportResult importEvents(String text, {required List<OrientationAppointment> existing}) {
    final events = <OrientationAppointment>[];
    final blocks = RegExp(r'BEGIN:VEVENT(.*?)END:VEVENT', dotAll: true).allMatches(text);
    for (final match in blocks) {
      final block = match.group(1) ?? '';
      final start = _date(_value(block, 'DTSTART'));
      if (start == null) continue;
      final end = _date(_value(block, 'DTEND'));
      final title = _unescape(_value(block, 'SUMMARY')).trim();
      final notes = _unescape(_value(block, 'DESCRIPTION')).trim();
      final uid = _value(block, 'UID').trim();
      events.add(OrientationAppointment(id: uid.isEmpty ? 'ics-${start.microsecondsSinceEpoch}' : 'ics-$uid', title: title.isEmpty ? 'Cita importada' : title, date: start, end: end, status: 'pending', notes: notes.isEmpty ? 'Importado desde ICS' : notes));
    }
    final duplicates = events.where((event) => existing.any((item) => item.title.toLowerCase() == event.title.toLowerCase() && item.date.difference(event.date).inMinutes.abs() <= 5)).toList();
    return IcsImportResult(events, duplicates);
  }

  String _value(String block, String key) {
    final match = RegExp('(?:^|\\n)$key(?:;[^:]*)?:(.*)', multiLine: true).firstMatch(block);
    return match?.group(1)?.trim() ?? '';
  }

  DateTime? _date(String value) {
    if (value.isEmpty) return null;
    final normalized = value.replaceAll('Z', '');
    try {
      if (normalized.length == 8) return DateTime.utc(int.parse(normalized.substring(0, 4)), int.parse(normalized.substring(4, 6)), int.parse(normalized.substring(6, 8))).toLocal();
      if (normalized.length >= 15) return DateTime.utc(int.parse(normalized.substring(0, 4)), int.parse(normalized.substring(4, 6)), int.parse(normalized.substring(6, 8)), int.parse(normalized.substring(9, 11)), int.parse(normalized.substring(11, 13)), int.parse(normalized.substring(13, 15))).toLocal();
    } catch (_) {
      return DateTime.tryParse(value)?.toLocal();
    }
    return null;
  }

  String _format(DateTime value) => '${value.toUtc().toIso8601String().replaceAll(RegExp(r'[-:]'), '').split('.').first}Z';
  String _escape(String value) => value.replaceAll('\\', r'\\').replaceAll(';', r'\;').replaceAll(',', r'\,').replaceAll('\n', r'\n');
  String _unescape(String value) => value.replaceAll(r'\n', '\n').replaceAll(r'\,', ',').replaceAll(r'\;', ';').replaceAll(r'\\', '\\');
}
