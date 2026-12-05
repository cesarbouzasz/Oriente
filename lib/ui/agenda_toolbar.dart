import 'package:flutter/material.dart';

class AgendaToolbar extends StatelessWidget {
  const AgendaToolbar({super.key, this.status, required this.student, required this.professional, required this.center, required this.group, required this.resource, required this.onStatus, required this.onStudent, required this.onProfessional, required this.onCenter, required this.onGroup, required this.onResource, required this.onExport, required this.onExportCsv, required this.onImport, required this.onImportCsv});
  final String? status;
  final String student;
  final String professional;
  final String center;
  final String group;
  final String resource;
  final ValueChanged<String?> onStatus;
  final ValueChanged<String> onStudent;
  final ValueChanged<String> onProfessional;
  final ValueChanged<String> onCenter;
  final ValueChanged<String> onGroup;
  final ValueChanged<String> onResource;
  final VoidCallback onExport;
  final VoidCallback onExportCsv;
  final VoidCallback onImport;
  final VoidCallback onImportCsv;

  void _clear() {
    onStatus(null);
    onStudent('');
    onProfessional('');
    onCenter('');
    onGroup('');
    onResource('');
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            DropdownButton<String?>(
              value: status,
              hint: const Text('Estado'),
              items: const [
                DropdownMenuItem<String?>(value: null, child: Text('Todos los estados')),
                DropdownMenuItem(value: 'pending', child: Text('Pendientes')),
                DropdownMenuItem(value: 'confirmed', child: Text('Confirmadas')),
                DropdownMenuItem(value: 'completed', child: Text('Realizadas')),
                DropdownMenuItem(value: 'cancelled', child: Text('Canceladas')),
                DropdownMenuItem(value: 'no_show', child: Text('No presentados')),
              ],
              onChanged: onStatus,
            ),
            _field('Profesional o ID', professional, onProfessional),
            _field('Alumno o ID', student, onStudent),
            _field('Centro o ID', center, onCenter),
            _field('Grupo o ID', group, onGroup),
            _field('Recurso / despacho', resource, onResource),
            OutlinedButton.icon(onPressed: _clear, icon: const Icon(Icons.clear_all), label: const Text('Limpiar filtros')),
            OutlinedButton.icon(onPressed: onExport, icon: const Icon(Icons.download), label: const Text('Exportar ICS')),
            OutlinedButton.icon(onPressed: onExportCsv, icon: const Icon(Icons.table_view), label: const Text('Exportar CSV')),
            OutlinedButton.icon(onPressed: onImport, icon: const Icon(Icons.upload), label: const Text('Importar ICS')),
            OutlinedButton.icon(onPressed: onImportCsv, icon: const Icon(Icons.file_upload_outlined), label: const Text('Importar CSV')),
          ],
        ),
      ),
    );
  }

  Widget _field(String label, String value, ValueChanged<String> changed) => SizedBox(width: label.startsWith('Recurso') ? 170 : 155, child: TextFormField(initialValue: value, decoration: InputDecoration(labelText: label, isDense: true, suffixIcon: value.isEmpty ? null : const Icon(Icons.filter_alt, size: 16)), onChanged: changed));
}
