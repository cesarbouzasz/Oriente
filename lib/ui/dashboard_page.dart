import 'dart:convert';
import 'dart:typed_data';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:path/path.dart' as p;
import 'dart:async';

import '../db/encrypted_database.dart';
import '../db/orientation_repository.dart';
import '../core/app_languages.dart';
import '../models/orientation_models.dart';
import '../services/ics_calendar_service.dart';
import '../services/local_reminder_service.dart';
import '../services/backup_service.dart';
import '../services/portable_storage_service.dart';
import 'agenda_toolbar.dart';
import 'records_pages.dart';
import 'settings_page.dart';
import 'service_types_page.dart';
import 'login_page.dart';
import 'student_case_page.dart';
import 'local_document_viewer_page.dart';

List<List<String>> _parseSemicolonCsv(String text) {
  final result = <List<String>>[];
  var row = <String>[];
  var field = StringBuffer();
  var quoted = false;
  for (var i = 0; i < text.length; i++) {
    final char = text[i];
    if (char == '"') {
      if (quoted && i + 1 < text.length && text[i + 1] == '"') { field.write('"'); i++; } else { quoted = !quoted; }
    } else if (!quoted && char == ';') {
      row.add(field.toString()); field = StringBuffer();
    } else if (!quoted && (char == '\n' || char == '\r')) {
      if (char == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
      row.add(field.toString()); field = StringBuffer();
      if (row.any((item) => item.isNotEmpty)) result.add(row);
      row = <String>[];
    } else {
      field.write(char);
    }
  }
  if (field.length > 0 || row.isNotEmpty) { row.add(field.toString()); result.add(row); }
  return result;
}

class DashboardPage extends StatefulWidget {
  const DashboardPage({required this.database, required this.databasePath, super.key});
  final EncryptedDatabase database;
  final String databasePath;
  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> with WidgetsBindingObserver {
  int _selected = 0;
  late final OrientationRepository _preferencesRepository = OrientationRepository(widget.database);
  AppPreferences _preferences = const AppPreferences();
  AppLanguage _language = AppLanguage.spanish;
  Timer? _lockTimer;
  Timer? _backupTimer;
  final _backupService = BackupService();
  final _portableStorage = PortableStorageService();
  bool _locking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _preferences = _preferencesRepository.preferences();
    _language = AppLanguages.fromCode(_preferences.language);
    _preferencesRepository.logAudit(eventType: 'dashboard_opened', entityType: 'session');
    _resetLockTimer();
    _scheduleBackups();
  }

  @override
  void dispose() {
    _lockTimer?.cancel();
    _backupTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if ((state == AppLifecycleState.paused || state == AppLifecycleState.inactive) && _preferences.lockOnBackground && _preferences.lockEnabled) {
      _lock();
    } else if (state == AppLifecycleState.resumed) {
      _resetLockTimer();
    }
  }

  void _resetLockTimer() {
    if (!mounted || _locking || !_preferences.lockEnabled) {
      _lockTimer?.cancel();
      return;
    }
    _lockTimer?.cancel();
    _lockTimer = Timer(Duration(minutes: _preferences.lockMinutes), _lock);
  }

  void _scheduleBackups() {
    _backupTimer?.cancel();
    if (!_preferences.scheduledBackups) return;
    final duration = {'hourly': const Duration(hours: 1), 'weekly': const Duration(days: 7)}[_preferences.backupFrequency] ?? const Duration(days: 1);
    _backupTimer = Timer.periodic(duration, (_) => _createPortableBackup(silent: true));
  }

  Future<bool> _createPortableBackup({bool silent = false}) async {
    try {
      final root = await _portableStorage.root();
      final directory = Directory(p.join(root.path, 'backups'));
      await directory.create(recursive: true);
      final backup = await _backupService.createBackup(databasePath: widget.databasePath, destinationDirectory: directory.path, keepLatest: _preferences.backupKeepLatest);
      final bytes = await backup.readAsBytes();
      _preferencesRepository.recordBackup(path: backup.path, sha256: sha256.convert(bytes).toString(), sizeBytes: bytes.length);
      _preferencesRepository.logAudit(eventType: 'scheduled_backup_created', entityType: 'database', details: backup.path);
      if (!silent && mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Backup cifrado creado y verificado.')));
      return true;
    } catch (error) {
      if (!silent && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo crear el backup: $error')));
      return false;
    }
  }

  Future<void> _lock() async {
    if (_locking || !mounted) return;
    if (_preferences.backupBeforeLogout) {
      final choice = await showDialog<String>(context: context, builder: (context) => AlertDialog(title: const Text('Cerrar sesión'), content: const Text('¿Quieres crear un backup cifrado antes de cerrar la sesión?'), actions: [TextButton(onPressed: () => Navigator.pop(context, 'cancel'), child: const Text('Cancelar')), TextButton(onPressed: () => Navigator.pop(context, 'without'), child: const Text('Cerrar sin backup')), FilledButton(onPressed: () => Navigator.pop(context, 'backup'), child: const Text('Crear backup y cerrar'))])) ?? 'cancel';
      if (choice == 'cancel') return;
      if (choice == 'backup' && !await _createPortableBackup()) return;
    }
    _locking = true;
    _lockTimer?.cancel();
    _preferencesRepository.logAudit(eventType: 'session_locked', entityType: 'session', details: 'Bloqueo automático o cambio de aplicación');
    await widget.database.close();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginPage()), (_) => false);
  }

  void _applyPreferences(AppPreferences value) { setState(() { _preferences = value; _language = AppLanguages.fromCode(value.language); }); _resetLockTimer(); _scheduleBackups(); }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _OverviewPage(database: widget.database, initialCalendar: _preferences.calendar, notesStyle: _preferences.notes, onOpenCenters: () => setState(() => _selected = 3)),
      _SectionPage(title: 'Evaluación y Diagnóstico', icon: Icons.fact_check, items: const ['Pruebas psicopedagógicas', 'Informes', 'Dictámenes'], onItem: (item) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => _FunctionalModulePage(title: item, icon: Icons.fact_check, database: widget.database))), footer: FilledButton.icon(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ServiceTypesPage(database: widget.database))), icon: const Icon(Icons.tune), label: const Text('Configurar tipos de sesión'))),
      _SectionPage(title: 'Coordinación', icon: Icons.groups, items: const ['Tutorías', 'Familias', 'Servicios externos'], onItem: (item) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => _FunctionalModulePage(title: item, icon: Icons.groups, database: widget.database)))),
      RecordsPage(database: widget.database),
      SettingsPage(database: widget.database, databasePath: widget.databasePath, initialPreferences: _preferences, onSaved: _applyPreferences, onExit: () => setState(() => _selected = 0)),
    ];
    return LayoutBuilder(builder: (context, constraints) {
      final desktop = constraints.maxWidth >= 900;
      final content = AnimatedSwitcher(duration: const Duration(milliseconds: 220), child: KeyedSubtree(key: ValueKey(_selected), child: pages[_selected]));
      final strings = AppStrings(_language);
      final baseTheme = Theme.of(context);
      final fontFamily = _preferences.fontFamily == 'System' ? null : _preferences.fontFamily.toLowerCase();
      final themed = baseTheme.copyWith(
        scaffoldBackgroundColor: Color(_preferences.backgroundColor),
        textTheme: baseTheme.textTheme.apply(fontFamily: fontFamily, bodyColor: Color(_preferences.textColor), displayColor: Color(_preferences.textColor), fontSizeFactor: _preferences.fontScale),
        inputDecorationTheme: baseTheme.inputDecorationTheme.copyWith(floatingLabelStyle: TextStyle(color: Color(_preferences.textColor))),
      );
      return Listener(onPointerDown: (_) => _resetLockTimer(), child: Theme(data: themed, child: Scaffold(
        appBar: AppBar(
          title: Text(strings.get('app')),
          actions: [IconButton(onPressed: () => showSearch<void>(context: context, delegate: _GlobalSearchDelegate(widget.database)), icon: const Icon(Icons.search), tooltip: strings.get('search'))],
          bottom: PreferredSize(preferredSize: const Size.fromHeight(42), child: _topMenuBar()),
        ),
        drawer: _preferences.navigation == 'drawer' ? Drawer(child: SafeArea(child: ListView(children: [const DrawerHeader(child: Text('Navegación')), ..._drawerItems()]))) : null,
        body: _preferences.navigation == 'grid' ? _gridShell(content, desktop) : desktop ? Row(children: [NavigationRail(selectedIndex: _selected, onDestinationSelected: (v) => setState(() => _selected = v), labelType: NavigationRailLabelType.all, destinations: _destinations()), Expanded(child: content)]) : content,
        bottomNavigationBar: _preferences.navigation == 'tabs' && !desktop ? NavigationBar(selectedIndex: _selected, onDestinationSelected: (v) => setState(() => _selected = v), destinations: _destinations().map((d) => NavigationDestination(icon: d.icon, selectedIcon: d.selectedIcon, label: (d.label as Text).data ?? '')).toList()) : null,
      )));
    });
  }

  Widget _topMenuBar() {
    return Align(
      alignment: Alignment.centerLeft,
      child: MenuBar(
        style: MenuStyle(backgroundColor: const WidgetStatePropertyAll(Color(0xffeef8ff)), padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 8))),
        children: [
          SubmenuButton(menuChildren: [
            MenuItemButton(onPressed: () => setState(() => _selected = 0), child: const Text('Panel de atención')),
            MenuItemButton(onPressed: () => setState(() => _selected = 3), child: const Text('Centros y fichas')),
          ], child: const Text('Archivo')),
          SubmenuButton(menuChildren: [
            MenuItemButton(onPressed: () => setState(() => _selected = 1), child: const Text('Vista general')),
            MenuItemButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => _FunctionalModulePage(title: 'Pruebas psicopedagógicas', icon: Icons.fact_check, database: widget.database))), child: const Text('Pruebas psicopedagógicas')),
            MenuItemButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => _FunctionalModulePage(title: 'Informes', icon: Icons.description, database: widget.database))), child: const Text('Informes')),
            MenuItemButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => _FunctionalModulePage(title: 'Dictámenes', icon: Icons.gavel, database: widget.database))), child: const Text('Dictámenes')),
          ], child: const Text('Evaluación')),
          SubmenuButton(menuChildren: [
            MenuItemButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => _FunctionalModulePage(title: 'Tutorías', icon: Icons.school, database: widget.database))), child: const Text('Tutorías')),
            MenuItemButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => _FunctionalModulePage(title: 'Familias', icon: Icons.family_restroom, database: widget.database))), child: const Text('Familias')),
            MenuItemButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => _FunctionalModulePage(title: 'Servicios externos', icon: Icons.business, database: widget.database))), child: const Text('Servicios externos')),
          ], child: const Text('Coordinación')),
          SubmenuButton(menuChildren: [
            MenuItemButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => RecordsPage(database: widget.database))), child: const Text('Centros y fichas')),
            MenuItemButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => RecordsPage(database: widget.database))), child: const Text('Alumnos')),
            MenuItemButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => RecordsPage(database: widget.database))), child: const Text('Profesionales')),
          ], child: const Text('Personas')),
          SubmenuButton(menuChildren: [
            MenuItemButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ServiceTypesPage(database: widget.database))), child: const Text('Tipos de sesión')),
            MenuItemButton(onPressed: () => setState(() => _selected = 4), child: const Text('Diseño y seguridad')),
          ], child: const Text('Configuración')),
          MenuItemButton(onPressed: () => _lock(), child: const Text('Bloquear sesión')),
        ],
      ),
    );
  }

  Widget _gridShell(Widget content, bool desktop) {
    if (desktop) return Row(children: [SizedBox(width: 250, child: GridView.count(crossAxisCount: 1, padding: const EdgeInsets.all(12), childAspectRatio: 3.2, children: _gridItems())), Expanded(child: content)]);
    return Column(children: [SizedBox(height: 104, child: GridView.count(crossAxisCount: 3, padding: const EdgeInsets.all(8), childAspectRatio: 1.55, children: _gridItems())), Expanded(child: content)]);
  }

  List<Widget> _gridItems() { final s = AppStrings(_language); final labels = [s.get('attention'), s.get('evaluation'), s.get('coordination'), s.get('centers'), s.get('settings')]; return List.generate(_destinations().length, (index) => Card(child: InkWell(onTap: () => setState(() => _selected = index), borderRadius: BorderRadius.circular(14), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [_destinations()[index].selectedIcon, const SizedBox(height: 3), Text(labels[index])])))); }

  List<Widget> _drawerItems() { final s = AppStrings(_language); final labels = [s.get('attention'), s.get('evaluation'), s.get('coordination'), s.get('centers'), s.get('settings')]; return List.generate(_destinations().length, (index) => ListTile(leading: _destinations()[index].selectedIcon, title: Text(labels[index]), selected: _selected == index, onTap: () { setState(() => _selected = index); Navigator.pop(context); })); }

  List<NavigationRailDestination> _destinations() { final s = AppStrings(_language); return [
    NavigationRailDestination(icon: const Icon(Icons.support_agent), label: Text(s.get('attention')), selectedIcon: const Icon(Icons.support_agent)),
    NavigationRailDestination(icon: const Icon(Icons.fact_check_outlined), label: Text(s.get('evaluation')), selectedIcon: const Icon(Icons.fact_check)),
    NavigationRailDestination(icon: const Icon(Icons.groups_outlined), label: Text(s.get('coordination')), selectedIcon: const Icon(Icons.groups)),
    NavigationRailDestination(icon: const Icon(Icons.school_outlined), label: Text(s.get('centers')), selectedIcon: const Icon(Icons.school)),
    NavigationRailDestination(icon: const Icon(Icons.settings_outlined), label: Text(s.get('settings')), selectedIcon: const Icon(Icons.settings)),
  ]; }
}

class _GlobalSearchDelegate extends SearchDelegate<void> {
  _GlobalSearchDelegate(this.database) : super(searchFieldLabel: 'Buscar alumnos, centros, profesionales o documentos');
  final EncryptedDatabase database;

  OrientationRepository get repository => OrientationRepository(database);

  Future<void> _openDocument(BuildContext context, Map<String, Object?> document) async {
    close(context, null);
    final studentId = document['student_id'] as String?;
    final student = studentId == null ? null : repository.studentById(studentId);
    if (student != null) {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => StudentCasePage(database: database, student: student)));
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => LocalDocumentViewerPage(row: document, database: database)));
  }

  @override
  List<Widget>? buildActions(BuildContext context) => [
    if (query.isNotEmpty) IconButton(onPressed: () => query = '', icon: const Icon(Icons.clear), tooltip: 'Limpiar'),
  ];

  @override
  Widget? buildLeading(BuildContext context) => IconButton(onPressed: () => close(context, null), icon: const Icon(Icons.arrow_back), tooltip: 'Volver');

  @override
  Widget buildResults(BuildContext context) {
    final term = query.trim();
    if (term.isEmpty) return const Center(child: Text('Escribe un nombre, identificador, centro o texto documental.'));
    final students = repository.students(query: term);
    final centers = repository.centers(query: term);
    final professionals = repository.professionals(query: term);
    final documents = repository.allDocumentVersions().where((row) => row.values.any((value) => '${value ?? ''}'.toLowerCase().contains(term.toLowerCase()))).toList();
    final total = students.length + centers.length + professionals.length + documents.length;
    if (total == 0) return const Center(child: Text('No se han encontrado resultados.'));
    return ListView(padding: const EdgeInsets.all(12), children: [
      if (students.isNotEmpty) ...[
        const ListTile(title: Text('Alumnos', style: TextStyle(fontWeight: FontWeight.bold))),
        ...students.map((student) => ListTile(leading: const Icon(Icons.school), title: Text(student.name), subtitle: Text('ID: ${student.id} · ${student.course.isEmpty ? student.groupId : student.course}'), onTap: () { close(context, null); Navigator.of(context).push(MaterialPageRoute(builder: (_) => StudentCasePage(database: database, student: student))); })),
      ],
      if (centers.isNotEmpty) ...[
        const ListTile(title: Text('Centros', style: TextStyle(fontWeight: FontWeight.bold))),
        ...centers.map((center) => ListTile(leading: const Icon(Icons.business), title: Text('${center['name']}'), subtitle: Text('ID: ${center['id']} · ${center['address'] ?? ''}'), onTap: () { close(context, null); Navigator.of(context).push(MaterialPageRoute(builder: (_) => RecordsPage(database: database))); })),
      ],
      if (professionals.isNotEmpty) ...[
        const ListTile(title: Text('Profesionales', style: TextStyle(fontWeight: FontWeight.bold))),
        ...professionals.map((professional) => ListTile(leading: const Icon(Icons.person_outline), title: Text(professional.name), subtitle: Text('${professional.role} · ID: ${professional.id}'), onTap: () { close(context, null); Navigator.of(context).push(MaterialPageRoute(builder: (_) => RecordsPage(database: database))); })),
      ],
      if (documents.isNotEmpty) ...[
        const ListTile(title: Text('Documentos vinculados', style: TextStyle(fontWeight: FontWeight.bold))),
        ...documents.map((document) => ListTile(leading: const Icon(Icons.description_outlined), title: Text('${document['title']}'), subtitle: Text('${document['document_type']} · ${document['status']} · ${document['file_path']}'), onTap: () => _openDocument(context, document))),
      ],
    ]);
  }

  @override
  Widget buildSuggestions(BuildContext context) => buildResults(context);
}

enum AgendaMode { day, week, month }

class _OverviewPage extends StatefulWidget {
  const _OverviewPage({required this.database, required this.onOpenCenters, this.initialCalendar = 'week', this.notesStyle = 'paper'});
  final EncryptedDatabase database;
  final VoidCallback onOpenCenters;
  final String initialCalendar;
  final String notesStyle;
  @override
  State<_OverviewPage> createState() => _OverviewPageState();
}

class _OverviewPageState extends State<_OverviewPage> {
  late final OrientationRepository _repository = OrientationRepository(widget.database);
  late AgendaMode _mode;
  DateTime _focusedDay = DateTime.now();
  DateTime _selectedDay = DateTime.now();
  List<OrientationAppointment> _appointments = const [];
  String? _statusFilter;
  String _studentFilter = '';
  String _professionalFilter = '';
  String _centerFilter = '';
  String _groupFilter = '';
  String _resourceFilter = '';
  final _ics = IcsCalendarService();

  @override
  void initState() {
    super.initState();
    _mode = {'day': AgendaMode.day, 'month': AgendaMode.month}[widget.initialCalendar] ?? AgendaMode.week;
    final start = DateTime(_focusedDay.year, _focusedDay.month - 2);
    final end = DateTime(_focusedDay.year, _focusedDay.month + 3);
    _appointments = _repository.appointments(from: start, to: end, studentId: _studentFilter.isEmpty ? null : _studentFilter, status: _statusFilter, professionalId: _professionalFilter.isEmpty ? null : _professionalFilter, centerId: _centerFilter.isEmpty ? null : _centerFilter, groupId: _groupFilter.isEmpty ? null : _groupFilter, resource: _resourceFilter.isEmpty ? null : _resourceFilter);
  }

  void _reload() {
    final start = DateTime(_focusedDay.year, _focusedDay.month - 2);
    final end = DateTime(_focusedDay.year, _focusedDay.month + 3);
    setState(() => _appointments = _repository.appointments(from: start, to: end, studentId: _studentFilter.isEmpty ? null : _studentFilter, status: _statusFilter, professionalId: _professionalFilter.isEmpty ? null : _professionalFilter, centerId: _centerFilter.isEmpty ? null : _centerFilter, groupId: _groupFilter.isEmpty ? null : _groupFilter, resource: _resourceFilter.isEmpty ? null : _resourceFilter));
  }

  @override
  void didUpdateWidget(covariant _OverviewPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialCalendar != widget.initialCalendar) {
      setState(() => _mode = {'day': AgendaMode.day, 'month': AgendaMode.month}[widget.initialCalendar] ?? AgendaMode.week);
    }
  }

  List<OrientationAppointment> _eventsForDay(DateTime day) => _appointments.where((item) => isSameDay(item.date, day)).toList();

  String? _resolveStudent(String value) { final term = value.trim(); if (term.isEmpty) return null; final rows = _repository.students(query: term); if (rows.isEmpty) return null; return rows.firstWhere((item) => item.id == term, orElse: () => rows.first).id; }
  String? _resolveProfessional(String value) { final term = value.trim(); if (term.isEmpty) return null; final rows = _repository.professionals(query: term); if (rows.isEmpty) return null; return rows.firstWhere((item) => item.id == term, orElse: () => rows.first).id; }
  String? _resolveCenter(String value) { final term = value.trim(); if (term.isEmpty) return null; final rows = _repository.centers(query: term); if (rows.isEmpty) return null; return rows.firstWhere((item) => item['id'] == term, orElse: () => rows.first)['id'] as String; }
  String? _resolveGroup(String value) { final term = value.trim(); if (term.isEmpty) return null; final rows = _repository.groups(); final matches = rows.where((item) => '${item['id']}'.toLowerCase() == term.toLowerCase() || '${item['name']}'.toLowerCase().contains(term.toLowerCase())).toList(); return matches.isEmpty ? null : matches.first['id'] as String; }

  Future<void> _newAppointment() async {
    final title = TextEditingController();
    final notes = TextEditingController();
    final student = TextEditingController();
    final professional = TextEditingController();
    final center = TextEditingController();
    final group = TextEditingController();
    final resource = TextEditingController();
    final date = await showDatePicker(context: context, firstDate: DateTime(2020), lastDate: DateTime(2035), initialDate: _selectedDay);
    if (date == null || !mounted) return;
    final startTime = await showTimePicker(context: context, initialTime: TimeOfDay.now());
    if (startTime == null || !mounted) return;
    final endTime = await showTimePicker(context: context, initialTime: TimeOfDay(hour: (startTime.hour + 1) % 24, minute: startTime.minute));
    if (endTime == null || !mounted) return;
    var status = 'pending'; var color = 0; var recurrence = ''; var reminder = 60;
    final save = await showDialog<bool>(context: context, builder: (context) => StatefulBuilder(builder: (context, setDialog) => AlertDialog(title: const Text('Nueva cita'), content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [TextField(controller: title, decoration: const InputDecoration(labelText: 'Título')), TextField(controller: student, decoration: const InputDecoration(labelText: 'Alumno o ID (opcional)')), TextField(controller: professional, decoration: const InputDecoration(labelText: 'Profesional o ID (opcional)')), TextField(controller: center, decoration: const InputDecoration(labelText: 'Centro o ID (opcional)')), TextField(controller: group, decoration: const InputDecoration(labelText: 'Grupo o ID (opcional)')), TextField(controller: resource, decoration: const InputDecoration(labelText: 'Recurso o despacho')), TextField(controller: notes, decoration: const InputDecoration(labelText: 'Notas')), DropdownButtonFormField<String>(value: status, decoration: const InputDecoration(labelText: 'Estado'), items: const [DropdownMenuItem(value: 'pending', child: Text('Pendiente')), DropdownMenuItem(value: 'confirmed', child: Text('Confirmada')), DropdownMenuItem(value: 'completed', child: Text('Realizada')), DropdownMenuItem(value: 'cancelled', child: Text('Cancelada')), DropdownMenuItem(value: 'no_show', child: Text('No presentado'))], onChanged: (value) { if (value != null) setDialog(() => status = value); }), DropdownButtonFormField<int>(value: color, decoration: const InputDecoration(labelText: 'Color de tipo'), items: const [DropdownMenuItem(value: 0, child: Text('Turquesa')), DropdownMenuItem(value: 1, child: Text('Azul')), DropdownMenuItem(value: 2, child: Text('Naranja')), DropdownMenuItem(value: 3, child: Text('Violeta')), DropdownMenuItem(value: 4, child: Text('Rojo'))], onChanged: (value) { if (value != null) setDialog(() => color = value); }), DropdownButtonFormField<String>(value: recurrence, decoration: const InputDecoration(labelText: 'Recurrencia'), items: const [DropdownMenuItem(value: '', child: Text('Sin recurrencia')), DropdownMenuItem(value: 'weekly', child: Text('Semanal'))], onChanged: (value) { if (value != null) setDialog(() => recurrence = value); }), DropdownButtonFormField<int>(value: reminder, decoration: const InputDecoration(labelText: 'Recordatorio'), items: const [DropdownMenuItem(value: 0, child: Text('Sin recordatorio')), DropdownMenuItem(value: 60, child: Text('1 hora antes')), DropdownMenuItem(value: 1440, child: Text('24 horas antes'))], onChanged: (value) { if (value != null) setDialog(() => reminder = value); })])), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Guardar'))]))) ?? false;
    if (save && title.text.trim().isNotEmpty) {
      final start = DateTime(date.year, date.month, date.day, startTime.hour, startTime.minute);
      final end = DateTime(date.year, date.month, date.day, endTime.hour, endTime.minute);
      if (!end.isAfter(start)) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('La hora de fin debe ser posterior a la de inicio.')));
        title.dispose(); notes.dispose(); student.dispose(); professional.dispose(); center.dispose(); group.dispose(); resource.dispose();
        return;
      }
      if (_repository.hasOverlap(start: start, end: end)) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Existe un solapamiento con otra cita.')));
        title.dispose(); notes.dispose(); student.dispose(); professional.dispose(); center.dispose(); group.dispose(); resource.dispose();
        return;
      }
      final studentId = _resolveStudent(student.text);
      final professionalId = _resolveProfessional(professional.text);
      final centerId = _resolveCenter(center.text);
      final groupId = _resolveGroup(group.text);
      final id = _repository.createAppointment(title: title.text, date: start, end: end, studentId: studentId, professionalId: professionalId, centerId: centerId, groupId: groupId, resource: resource.text.trim(), notes: notes.text, status: status, color: color, recurrence: recurrence, reminderMinutes: reminder);
      await LocalReminderService.instance.scheduleForAppointment(OrientationAppointment(id: id, title: title.text, date: start, end: end, studentId: studentId, professionalId: professionalId, centerId: centerId, groupId: groupId, resource: resource.text.trim(), status: status, color: color, recurrence: recurrence, reminderMinutes: reminder, notes: notes.text));
      if (recurrence == 'weekly') {
        for (var week = 1; week <= 12; week++) {
          final nextStart = start.add(Duration(days: week * 7));
          final nextEnd = end.add(Duration(days: week * 7));
          final nextId = _repository.createAppointment(title: title.text, date: nextStart, end: nextEnd, studentId: studentId, professionalId: professionalId, centerId: centerId, groupId: groupId, resource: resource.text.trim(), notes: notes.text, status: status, color: color, recurrence: 'weekly', reminderMinutes: reminder);
          await LocalReminderService.instance.scheduleForAppointment(OrientationAppointment(id: nextId, title: title.text, date: nextStart, end: nextEnd, studentId: studentId, professionalId: professionalId, centerId: centerId, groupId: groupId, resource: resource.text.trim(), status: status, color: color, recurrence: 'weekly', reminderMinutes: reminder, notes: notes.text));
        }
      }
      _reload();
    }
    title.dispose(); notes.dispose(); student.dispose(); professional.dispose(); center.dispose(); group.dispose(); resource.dispose();
  }

  Future<void> _editAppointment(OrientationAppointment item) async {
    final selectedDate = await showDatePicker(context: context, firstDate: DateTime(2020), lastDate: DateTime(2035), initialDate: item.date);
    if (selectedDate == null || !mounted) return;
    final initialStart = TimeOfDay.fromDateTime(item.date);
    final initialEnd = TimeOfDay.fromDateTime(item.end ?? item.date.add(const Duration(hours: 1)));
    final selectedStart = await showTimePicker(context: context, initialTime: initialStart);
    if (selectedStart == null || !mounted) return;
    final selectedEnd = await showTimePicker(context: context, initialTime: initialEnd);
    if (selectedEnd == null || !mounted) return;
    final title = TextEditingController(text: item.title);
    final notes = TextEditingController(text: item.notes);
    final student = TextEditingController(text: item.studentId ?? '');
    final professional = TextEditingController(text: item.professionalId ?? '');
    final center = TextEditingController(text: item.centerId ?? '');
    final group = TextEditingController(text: item.groupId ?? '');
    final resource = TextEditingController(text: item.resource);
    var status = item.status;
    var color = item.color;
    var reminder = item.reminderMinutes;
    final save = await showDialog<bool>(context: context, builder: (context) => StatefulBuilder(builder: (context, setDialog) => AlertDialog(title: const Text('Editar cita'), content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [TextField(controller: title, decoration: const InputDecoration(labelText: 'Título')), TextField(controller: student, decoration: const InputDecoration(labelText: 'Alumno o ID (opcional)')), TextField(controller: professional, decoration: const InputDecoration(labelText: 'Profesional o ID (opcional)')), TextField(controller: center, decoration: const InputDecoration(labelText: 'Centro o ID (opcional)')), TextField(controller: group, decoration: const InputDecoration(labelText: 'Grupo o ID (opcional)')), TextField(controller: resource, decoration: const InputDecoration(labelText: 'Recurso o despacho')), TextField(controller: notes, minLines: 2, maxLines: 5, decoration: const InputDecoration(labelText: 'Notas')), DropdownButtonFormField<String>(value: status, decoration: const InputDecoration(labelText: 'Estado'), items: const [DropdownMenuItem(value: 'pending', child: Text('Pendiente')), DropdownMenuItem(value: 'confirmed', child: Text('Confirmada')), DropdownMenuItem(value: 'completed', child: Text('Realizada')), DropdownMenuItem(value: 'cancelled', child: Text('Cancelada')), DropdownMenuItem(value: 'no_show', child: Text('No presentado'))], onChanged: (value) { if (value != null) setDialog(() => status = value); }), DropdownButtonFormField<int>(value: color, decoration: const InputDecoration(labelText: 'Color'), items: const [DropdownMenuItem(value: 0, child: Text('Turquesa')), DropdownMenuItem(value: 1, child: Text('Azul')), DropdownMenuItem(value: 2, child: Text('Naranja')), DropdownMenuItem(value: 3, child: Text('Violeta')), DropdownMenuItem(value: 4, child: Text('Rojo'))], onChanged: (value) { if (value != null) setDialog(() => color = value); }), DropdownButtonFormField<int>(value: [0, 60, 1440].contains(reminder) ? reminder : 60, decoration: const InputDecoration(labelText: 'Recordatorio'), items: const [DropdownMenuItem(value: 0, child: Text('Sin recordatorio')), DropdownMenuItem(value: 60, child: Text('1 hora antes')), DropdownMenuItem(value: 1440, child: Text('24 horas antes'))], onChanged: (value) { if (value != null) setDialog(() => reminder = value); })])), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Guardar'))]))) ?? false;
    if (save && title.text.trim().isNotEmpty) {
      final start = DateTime(selectedDate.year, selectedDate.month, selectedDate.day, selectedStart.hour, selectedStart.minute);
      final end = DateTime(selectedDate.year, selectedDate.month, selectedDate.day, selectedEnd.hour, selectedEnd.minute);
      if (!end.isAfter(start)) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('La hora de fin debe ser posterior a la de inicio.'))); title.dispose(); notes.dispose(); student.dispose(); professional.dispose(); center.dispose(); group.dispose(); resource.dispose(); return; }
      final studentId = _resolveStudent(student.text);
      final professionalId = _resolveProfessional(professional.text);
      final centerId = _resolveCenter(center.text);
      final groupId = _resolveGroup(group.text);
      final resourceValue = resource.text.trim();
      if (_repository.hasOverlap(start: start, end: end, professionalId: professionalId, resource: resourceValue, excludeId: item.id)) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('El nuevo horario se solapa con otra cita.'))); title.dispose(); notes.dispose(); student.dispose(); professional.dispose(); center.dispose(); group.dispose(); resource.dispose(); return; }
      _repository.updateAppointment(OrientationAppointment(id: item.id, title: title.text.trim(), date: start, end: end, studentId: studentId, professionalId: professionalId, centerId: centerId, groupId: groupId, resource: resourceValue, status: status, color: color, recurrence: item.recurrence, reminderMinutes: reminder, notes: notes.text.trim()));
      await LocalReminderService.instance.scheduleForAppointment(OrientationAppointment(id: item.id, title: title.text.trim(), date: start, end: end, studentId: studentId, professionalId: professionalId, centerId: centerId, groupId: groupId, resource: resourceValue, status: status, color: color, recurrence: item.recurrence, reminderMinutes: reminder, notes: notes.text.trim()));
      _reload();
    }
    title.dispose(); notes.dispose(); student.dispose(); professional.dispose(); center.dispose(); group.dispose(); resource.dispose();
  }

  Future<void> _deleteAppointment(OrientationAppointment item) async {
    final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(title: const Text('Eliminar cita'), content: Text('¿Eliminar la cita “${item.title}”? Esta operación quedará registrada en la auditoría.'), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Eliminar'))])) ?? false;
    if (confirmed) { _repository.deleteAppointment(item.id); _reload(); }
  }

  Future<void> _exportIcs() async {
    await FilePicker.saveFile(fileName: 'agenda_cercano_oriente.ics', bytes: Uint8List.fromList(_ics.exportEvents(_appointments)));
    _repository.logAudit(eventType: 'calendar_exported', entityType: 'agenda', details: 'Eventos exportados: ${_appointments.length}');
  }

  Future<void> _exportCsv() async {
    String csv(Object? value) => '"${'${value ?? ''}'.replaceAll('"', '""').replaceAll('\r\n', '\n').replaceAll('\r', '\n')}"';
    final rows = <List<Object?>>[
      ['id', 'titulo', 'inicio', 'fin', 'estado', 'alumno_id', 'alumno', 'profesional_id', 'profesional', 'centro_id', 'centro', 'grupo_id', 'grupo', 'recurso', 'recurrencia', 'recordatorio_minutos', 'notas'],
      ..._appointments.map((event) => [event.id, event.title, event.date.toIso8601String(), event.end?.toIso8601String() ?? '', event.status, event.studentId ?? '', event.studentName, event.professionalId ?? '', event.professionalName, event.centerId ?? '', event.centerName, event.groupId ?? '', event.groupName, event.resource, event.recurrence, event.reminderMinutes, event.notes]),
    ];
    final bytes = Uint8List.fromList(utf8.encode(rows.map((row) => row.map(csv).join(';')).join('\r\n')));
    await FilePicker.saveFile(fileName: 'agenda_cercano_oriente.csv', bytes: bytes);
    _repository.logAudit(eventType: 'calendar_exported', entityType: 'agenda', details: 'CSV · eventos exportados: ${_appointments.length}');
  }

  Future<void> _importCsv() async {
    final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['csv']);
    if (file == null) return;
    final rows = _parseSemicolonCsv(utf8.decode(await file.readAsBytes()));
    if (rows.length < 2 || rows.first.isEmpty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('El CSV no contiene una cabecera y al menos una cita.')));
      return;
    }
    final headers = rows.first.map((value) => value.trim().toLowerCase()).toList();
    String value(List<String> row, String name) { final index = headers.indexOf(name); return index >= 0 && index < row.length ? row[index].trim() : ''; }
    final pending = <OrientationAppointment>[];
    for (final row in rows.skip(1)) {
      final title = value(row, 'titulo');
      final date = DateTime.tryParse(value(row, 'inicio'))?.toLocal();
      if (title.isEmpty || date == null) continue;
      final endValue = value(row, 'fin');
      pending.add(OrientationAppointment(id: 'csv-${pending.length}', title: title, date: date, end: endValue.isEmpty ? null : DateTime.tryParse(endValue)?.toLocal(), studentId: _resolveStudent(value(row, 'alumno_id').isNotEmpty ? value(row, 'alumno_id') : value(row, 'alumno')), professionalId: _resolveProfessional(value(row, 'profesional_id').isNotEmpty ? value(row, 'profesional_id') : value(row, 'profesional')), centerId: _resolveCenter(value(row, 'centro_id').isNotEmpty ? value(row, 'centro_id') : value(row, 'centro')), groupId: _resolveGroup(value(row, 'grupo_id').isNotEmpty ? value(row, 'grupo_id') : value(row, 'grupo')), resource: value(row, 'recurso'), status: value(row, 'estado').isEmpty ? 'pending' : value(row, 'estado'), recurrence: value(row, 'recurrencia'), reminderMinutes: int.tryParse(value(row, 'recordatorio_minutos')) ?? 60, notes: value(row, 'notas')));
    }
    final duplicates = pending.where((event) => _appointments.any((existing) => existing.title.toLowerCase() == event.title.toLowerCase() && existing.date.difference(event.date).inMinutes.abs() <= 5)).toList();
    if (!mounted) return;
    final proceed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(title: const Text('Revisar importación CSV'), content: Text('${pending.length} cita(s) válidas. ${duplicates.length} parecen duplicadas. ¿Guardar las nuevas y omitir las duplicadas?'), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Guardar'))])) == true;
    if (!proceed) return;
    var saved = 0;
    for (final event in pending) {
      if (duplicates.contains(event)) continue;
      _repository.createAppointment(title: event.title, date: event.date, end: event.end, studentId: event.studentId, professionalId: event.professionalId, centerId: event.centerId, groupId: event.groupId, resource: event.resource, status: event.status, recurrence: event.recurrence, reminderMinutes: event.reminderMinutes, notes: event.notes);
      saved++;
    }
    _repository.logAudit(eventType: 'calendar_csv_imported', entityType: 'agenda', details: 'Guardadas: $saved; duplicadas: ${duplicates.length}');
    _reload();
  }

  Future<void> _importIcs() async {
    final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['ics']);
    if (file == null) return;
    final result = _ics.importEvents(utf8.decode(await file.readAsBytes()), existing: _appointments);
    if (!mounted) return;
    final proceed = result.duplicates.isEmpty
        ? true
        : (await showDialog<bool>(context: context, builder: (context) => AlertDialog(title: const Text('Eventos duplicados'), content: Text('${result.duplicates.length} evento(s) parecen duplicados. ¿Importar solo los nuevos?'), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Importar nuevos'))]))) == true;
    if (!proceed) return;
    for (final event in result.events) {
      _repository.createAppointment(title: event.title, date: event.date, end: event.end, status: event.status, notes: event.notes);
      await LocalReminderService.instance.scheduleForAppointment(event);
    }
    _repository.logAudit(eventType: 'calendar_imported', entityType: 'agenda', details: 'Eventos importados: ${result.events.length}; duplicados detectados: ${result.duplicates.length}');
    _reload();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
    final wide = constraints.maxWidth >= 1100;
    final agenda = _buildAgenda();
    final notes = _NotesPanel(repository: _repository, style: widget.notesStyle, onChanged: _reload);
    return ListView(padding: const EdgeInsets.all(24), children: [
      agenda,
      const SizedBox(height: 16),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Atención Directa', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)), const SizedBox(height: 4), const Text('Citas, seguimiento y recordatorios del orientador.'), const SizedBox(height: 20), Wrap(spacing: 12, runSpacing: 12, children: [_ActionCard(icon: Icons.person_search, title: 'Nueva atención', onTap: () {}), _ActionCard(icon: Icons.event_available, title: 'Nueva cita', onTap: _newAppointment), _ActionCard(icon: Icons.school, title: 'Gestionar centros', onTap: widget.onOpenCenters)])])), if (wide) const SizedBox(width: 24), if (wide) SizedBox(width: 330, child: notes)]), const SizedBox(height: 16), AgendaToolbar(status: _statusFilter, student: _studentFilter, professional: _professionalFilter, center: _centerFilter, group: _groupFilter, resource: _resourceFilter, onStatus: (value) { setState(() => _statusFilter = value); _reload(); }, onStudent: (value) { _studentFilter = value; _reload(); }, onProfessional: (value) { _professionalFilter = value; _reload(); }, onCenter: (value) { _centerFilter = value; _reload(); }, onGroup: (value) { _groupFilter = value; _reload(); }, onResource: (value) { _resourceFilter = value; _reload(); }, onExport: _exportIcs, onExportCsv: _exportCsv, onImport: _importIcs, onImportCsv: _importCsv), const SizedBox(height: 12), if (!wide) notes]);
  });

  Widget _buildAgenda() {
    final format = _mode == AgendaMode.month ? CalendarFormat.month : CalendarFormat.week;
    return RepaintBoundary(child: Card(child: Padding(padding: const EdgeInsets.fromLTRB(12, 12, 12, 18), child: Column(children: [Row(children: [Text('Agenda de citas', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)), const Spacer(), SegmentedButton<AgendaMode>(segments: const [ButtonSegment(value: AgendaMode.day, label: Text('Día')), ButtonSegment(value: AgendaMode.week, label: Text('Semana')), ButtonSegment(value: AgendaMode.month, label: Text('Mes'))], selected: {_mode}, onSelectionChanged: (value) => setState(() => _mode = value.first)), IconButton(onPressed: _newAppointment, icon: const Icon(Icons.add_circle_outline), tooltip: 'Nueva cita')]), if (_mode == AgendaMode.day) _DailyAgenda(date: _selectedDay, events: _eventsForDay(_selectedDay), onAdd: _newAppointment, onEdit: _editAppointment, onDelete: _deleteAppointment) else ...[TableCalendar<OrientationAppointment>(firstDay: DateTime.utc(2020), lastDay: DateTime.utc(2035), focusedDay: _focusedDay, selectedDayPredicate: (day) => isSameDay(day, _selectedDay), calendarFormat: format, availableCalendarFormats: {CalendarFormat.month: 'Mes', CalendarFormat.week: 'Semana'}, eventLoader: _eventsForDay, onDaySelected: (selected, focused) => setState(() { _selectedDay = selected; _focusedDay = focused; }), onPageChanged: (focused) { _focusedDay = focused; _reload(); }), if (_eventsForDay(_selectedDay).isNotEmpty) _DailyAgenda(date: _selectedDay, events: _eventsForDay(_selectedDay), onAdd: _newAppointment, onEdit: _editAppointment, onDelete: _deleteAppointment)]]))));
  }
}

class _DailyAgenda extends StatelessWidget {
  const _DailyAgenda({required this.date, required this.events, required this.onAdd, required this.onEdit, required this.onDelete});
  final DateTime date; final List<OrientationAppointment> events; final VoidCallback onAdd; final ValueChanged<OrientationAppointment> onEdit; final ValueChanged<OrientationAppointment> onDelete;
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(children: [Text(DateFormat('dd/MM/yyyy').format(date), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)), const Spacer(), IconButton(onPressed: onAdd, icon: const Icon(Icons.add), tooltip: 'Añadir cita')]), if (events.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 18), child: Text('No hay citas para este día.')) else ...events.map((event) { final tone = [Colors.teal, Colors.blue, Colors.orange, Colors.purple, Colors.red][event.color.clamp(0, 4)]; final time = event.end == null ? DateFormat('HH:mm').format(event.date) : '${DateFormat('HH:mm').format(event.date)}–${DateFormat('HH:mm').format(event.end!)}'; final links = [if (event.studentName.isNotEmpty) 'Alumno: ${event.studentName}', if (event.professionalName.isNotEmpty) 'Profesional: ${event.professionalName}', if (event.centerName.isNotEmpty) 'Centro: ${event.centerName}', if (event.groupName.isNotEmpty) 'Grupo: ${event.groupName}', if (event.resource.isNotEmpty) 'Recurso: ${event.resource}']; final details = [time, _statusLabel(event.status), ...links, if (event.notes.isNotEmpty) event.notes].join(' · '); return ListTile(contentPadding: EdgeInsets.zero, leading: Icon(Icons.event_available, color: tone), title: Text(event.title), subtitle: Text(details), trailing: Wrap(children: [IconButton(onPressed: () => onEdit(event), icon: const Icon(Icons.edit_outlined), tooltip: 'Editar cita'), IconButton(onPressed: () => onDelete(event), icon: const Icon(Icons.delete_outline), color: Colors.red, tooltip: 'Eliminar cita')])); })])));
}

String _statusLabel(String status) => {'pending': 'Pendiente', 'confirmed': 'Confirmada', 'completed': 'Realizada', 'cancelled': 'Cancelada', 'no_show': 'No presentado'}[status] ?? status;

class _NotesPanel extends StatefulWidget {
  const _NotesPanel({required this.repository, required this.onChanged, this.style = 'paper'});
  final OrientationRepository repository; final VoidCallback onChanged;
  final String style;
  @override
  State<_NotesPanel> createState() => _NotesPanelState();
}
class _NotesPanelState extends State<_NotesPanel> {
  static const _colors = [Color(0xfffff3b0), Color(0xffffd6a5), Color(0xffcaffbf), Color(0xffbde0fe), Color(0xffe4c1f9)];
  Future<void> _add() async {
    final title = TextEditingController(); final body = TextEditingController(); var color = 0;
    final save = await showDialog<bool>(context: context, builder: (context) => StatefulBuilder(builder: (context, setDialog) => AlertDialog(title: const Text('Nuevo post-it'), content: Column(mainAxisSize: MainAxisSize.min, children: [TextField(controller: title, decoration: const InputDecoration(labelText: 'Título')), TextField(controller: body, maxLines: 4, decoration: const InputDecoration(labelText: 'Recordatorio')), DropdownButtonFormField<int>(value: color, decoration: const InputDecoration(labelText: 'Color'), items: List.generate(_colors.length, (index) => DropdownMenuItem(value: index, child: Text('Color ${index + 1}'))), onChanged: (value) { if (value != null) setDialog(() => color = value); })]), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Guardar'))]))) ?? false;
    if (save && title.text.trim().isNotEmpty) { widget.repository.createNote(title: title.text, body: body.text, color: color); setState(() {}); widget.onChanged(); }
  }
  @override
  Widget build(BuildContext context) { final notes = widget.repository.notes(includeDone: true); final cork = widget.style == 'cork'; final minimal = widget.style == 'minimal'; final surface = cork ? const Color(0xffb8794b) : minimal ? const Color(0xffeef7f6) : Theme.of(context).colorScheme.surface; return Card(color: surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(minimal ? 4 : 20)), child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(children: [Icon(cork ? Icons.push_pin : Icons.push_pin_outlined), const SizedBox(width: 8), Text('Notas rápidas', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)), const Spacer(), IconButton(onPressed: _add, icon: const Icon(Icons.add), tooltip: 'Añadir nota')]), const Divider(), if (notes.isEmpty) const Padding(padding: EdgeInsets.all(12), child: Text('Añade un recordatorio puntual.')) else ...notes.take(5).map((note) => _NoteTile(note: note, color: _colors[note.color.clamp(0, _colors.length - 1)], repository: widget.repository, onChanged: () { setState(() {}); widget.onChanged(); }))]))); }
}

class _NoteTile extends StatelessWidget {
  const _NoteTile({required this.note, required this.color, required this.repository, required this.onChanged});
  final OrientatorNote note; final Color color; final OrientationRepository repository; final VoidCallback onChanged;
  @override
  Widget build(BuildContext context) => Container(margin: const EdgeInsets.only(bottom: 8), decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14)), child: ListTile(dense: true, leading: Checkbox(value: note.done, onChanged: (value) { repository.updateNote(OrientatorNote(id: note.id, title: note.title, body: note.body, color: note.color, done: value ?? false)); onChanged(); }), title: Text(note.title, style: TextStyle(decoration: note.done ? TextDecoration.lineThrough : null, fontWeight: FontWeight.w700)), subtitle: Text(note.body, maxLines: 3, overflow: TextOverflow.ellipsis), trailing: IconButton(onPressed: () { repository.deleteNote(note.id); onChanged(); }, icon: const Icon(Icons.close, size: 18))));
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({required this.icon, required this.title, required this.onTap});
  final IconData icon; final String title; final VoidCallback onTap;
  @override
  Widget build(BuildContext context) { final scheme = Theme.of(context).colorScheme; return SizedBox(width: 220, child: Card(child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(20), child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Container(width: 48, height: 48, decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(16)), child: Icon(icon, color: scheme.onPrimaryContainer)), const SizedBox(height: 14), Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)), const SizedBox(height: 4), Text('Acceder ahora', style: Theme.of(context).textTheme.bodySmall)]))))); }
}

class _SectionPage extends StatelessWidget {
  const _SectionPage({required this.title, required this.icon, required this.items, this.footer, this.onItem});
  final String title; final IconData icon; final List<String> items;
  final Widget? footer;
  final ValueChanged<String>? onItem;
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(24), children: [Row(children: [IconButton(onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_back)), Icon(icon, size: 40), const SizedBox(width: 12), Expanded(child: Text(title, style: Theme.of(context).textTheme.headlineMedium))]), const SizedBox(height: 16), ...items.map((item) => Card(child: ListTile(leading: Icon(icon), title: Text(item), trailing: const Icon(Icons.chevron_right), onTap: () => onItem?.call(item)))), if (footer != null) ...[const SizedBox(height: 16), footer!] ]);
}

class _FunctionalModulePage extends StatefulWidget {
  const _FunctionalModulePage({required this.title, required this.icon, required this.database});
  final String title; final IconData icon; final EncryptedDatabase database;
  @override
  State<_FunctionalModulePage> createState() => _FunctionalModulePageState();
}

class _FunctionalModulePageState extends State<_FunctionalModulePage> {
  late final OrientationRepository _repo = OrientationRepository(widget.database);
  String? _studentId;
  String _area = 'Lectura y escritura';
  final _title = TextEditingController();
  final _mainField = TextEditingController();
  final _notes = TextEditingController();
  String? _message;

  @override
  void dispose() { _title.dispose(); _mainField.dispose(); _notes.dispose(); super.dispose(); }

  void _save() {
    if (_studentId == null) { setState(() => _message = 'Selecciona primero un alumno o alumna.'); return; }
    final title = _title.text.trim().isEmpty ? widget.title : _title.text.trim();
    if (widget.title.startsWith('Pruebas')) {
      _repo.addEvaluation(studentId: _studentId!, instrument: title, area: _area, directScore: _mainField.text, scaledScore: '', percentile: '', notes: _notes.text);
    } else {
      _repo.createDocumentVersion(studentId: _studentId!, type: widget.title, title: title, contentHash: _notes.text);
    }
    setState(() { _message = 'Registro guardado y vinculado a la ficha del alumno.'; _title.clear(); _mainField.clear(); _notes.clear(); });
  }

  @override
  Widget build(BuildContext context) {
    final students = _repo.students();
    final documents = _studentId == null ? <Map<String, Object?>>[] : _repo.documentVersions(_studentId!);
    final isTest = widget.title.startsWith('Pruebas');
    return Scaffold(
      appBar: AppBar(title: Text(widget.title), leading: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back))),
      body: ListView(padding: const EdgeInsets.all(24), children: [
        Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Icon(widget.icon, size: 38, color: Theme.of(context).colorScheme.primary), const SizedBox(width: 12), Expanded(child: Text(widget.title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)))]),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(value: _studentId, decoration: const InputDecoration(labelText: 'Ficha de alumno asociada'), items: students.map((item) => DropdownMenuItem(value: item.id, child: Text(item.name))).toList(), onChanged: (value) => setState(() => _studentId = value)),
          const SizedBox(height: 12),
          TextField(controller: _title, decoration: InputDecoration(labelText: isTest ? 'Prueba o instrumento' : 'Título del documento')),
          if (isTest) DropdownButtonFormField<String>(value: _area, decoration: const InputDecoration(labelText: 'Área de valoración'), items: const [DropdownMenuItem(value: 'Lectura y escritura', child: Text('Lectura y escritura')), DropdownMenuItem(value: 'Matemáticas', child: Text('Matemáticas')), DropdownMenuItem(value: 'Atención y funciones ejecutivas', child: Text('Atención y funciones ejecutivas')), DropdownMenuItem(value: 'Lenguaje y comunicación', child: Text('Lenguaje y comunicación')), DropdownMenuItem(value: 'Socioemocional', child: Text('Socioemocional'))], onChanged: (value) { if (value != null) setState(() => _area = value); }),
          if (isTest) TextField(controller: _mainField, decoration: const InputDecoration(labelText: 'Puntuación directa / resultado principal')),
          TextField(controller: _notes, minLines: 4, maxLines: 8, decoration: const InputDecoration(labelText: 'Observaciones y texto del orientador', alignLabelWithHint: true)),
          const SizedBox(height: 14),
          FilledButton.icon(onPressed: _save, icon: const Icon(Icons.save_outlined), label: const Text('Guardar registro vinculado')),
          if (_message != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_message!, style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w700))),
        ]))),
        if (_studentId != null && !isTest) ...[
          const SizedBox(height: 16),
          Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Documentos vinculados', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            if (documents.isEmpty) const Text('Todavía no hay documentos para esta ficha.'),
            ...documents.map((doc) => ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.link), title: Text(doc['title'] as String), subtitle: Text('${doc['status']} · versión ${doc['version']}'), onTap: () => _showDocument(doc))),
          ]))),
        ],
      ]),
    );
  }

  Future<void> _showDocument(Map<String, Object?> doc) => showDialog<void>(context: context, builder: (context) => AlertDialog(title: Text(doc['title'] as String), content: Text('Documento vinculado a la ficha. Estado: ${doc['status']}.\nRuta: ${doc['file_path'] ?? 'pendiente de exportación'}'), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar'))]));
}

class _CentersPage extends StatelessWidget {
  const _CentersPage({required this.database});
  final EncryptedDatabase database;
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(24), children: [Text('CENTROS', style: Theme.of(context).textTheme.headlineMedium), const Text('Centros, grupos, alumnos y profesionales asociados.'), const SizedBox(height: 16), FilledButton.icon(onPressed: () {}, icon: const Icon(Icons.add), label: const Text('Añadir centro')), FilledButton.icon(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => RecordsPage(database: database))), icon: const Icon(Icons.badge), label: const Text('Gestionar alumnos y profesionales')), const Card(child: ListTile(leading: Icon(Icons.school), title: Text('Sin centros registrados'), subtitle: Text('La estructura está lista para añadir centros y grupos.')))]);
}
