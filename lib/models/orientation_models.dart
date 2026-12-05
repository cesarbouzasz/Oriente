class EducationCenter {
  const EducationCenter({required this.id, required this.name, this.address = '', this.photoPath = ''});
  final String id;
  final String name;
  final String address;
  final String photoPath;
}

class Student {
  const Student({required this.id, required this.name, required this.groupId, this.birthDate = '', this.course = '', this.notes = '', this.attentionLevel = 0, this.photoPath = ''});
  final String id;
  final String name;
  final String groupId;
  final String birthDate;
  final String course;
  final String notes;
  final int attentionLevel;
  final String photoPath;
}

class Professional {
  const Professional({required this.id, required this.name, required this.centerId, required this.role, this.notes = '', this.attentionLevel = 0});
  final String id;
  final String name;
  final String centerId;
  final String role;
  final String notes;
  final int attentionLevel;
}

class OrientationAppointment {
  const OrientationAppointment({required this.id, required this.title, required this.date, this.end, this.studentId, this.professionalId, this.centerId, this.groupId, this.studentName = '', this.professionalName = '', this.centerName = '', this.groupName = '', this.resource = '', this.status = 'pending', this.color = 0, this.recurrence = '', this.reminderMinutes = 60, this.notes = ''});
  final String id;
  final String title;
  final DateTime date;
  final DateTime? end;
  final String? studentId;
  final String? professionalId;
  final String? centerId;
  final String? groupId;
  final String studentName;
  final String professionalName;
  final String centerName;
  final String groupName;
  final String resource;
  final String status;
  final int color;
  final String recurrence;
  final int reminderMinutes;
  final String notes;
}

class OrientatorNote {
  const OrientatorNote({required this.id, required this.title, required this.body, this.color = 0, this.done = false});
  final String id;
  final String title;
  final String body;
  final int color;
  final bool done;
}

class OrientationServiceType {
  const OrientationServiceType({required this.id, required this.name, this.durationMinutes = 60, this.confidential = true, this.reminderMinutes = 60, this.templatePath = ''});
  final String id;
  final String name;
  final int durationMinutes;
  final bool confidential;
  final int reminderMinutes;
  final String templatePath;
}

class ServiceFormField {
  const ServiceFormField({required this.id, required this.serviceTypeId, required this.label, required this.type, this.required = false, this.confidential = true, this.options = ''});
  final String id;
  final String serviceTypeId;
  final String label;
  final String type;
  final bool required;
  final bool confidential;
  final String options;
}

class StudentImportDraft {
  const StudentImportDraft({this.name = '', this.birthDate = '', this.course = '', this.notes = '', required this.sourceText});
  final String name;
  final String birthDate;
  final String course;
  final String notes;
  final String sourceText;
}

class TemplateFieldProposal {
  TemplateFieldProposal({required this.key, required this.label, required this.value, required this.confidence, required this.origin, this.accepted = true});
  final String key;
  final String label;
  String value;
  final double confidence;
  final String origin;
  bool accepted;
}

class TemplateReviewDraft {
  TemplateReviewDraft({required this.fields, required this.sourceFormat, required this.sourceText, required this.templateFormat});
  final List<TemplateFieldProposal> fields;
  final String sourceFormat;
  final String sourceText;
  final String templateFormat;
}

class OrientationEvent {
  const OrientationEvent({required this.id, required this.title, required this.date, this.studentId});
  final String id;
  final String title;
  final DateTime date;
  final String? studentId;
}

class OrientationGroup {
  const OrientationGroup({required this.id, required this.name, required this.centerId});
  final String id;
  final String name;
  final String centerId;
}

class AppPreferences {
  const AppPreferences({this.navigation = 'grid', this.calendar = 'week', this.notes = 'paper', this.seedColor = 0xff087e8b, this.backgroundColor = 0xfff7fbff, this.textColor = 0xff123047, this.fontFamily = 'System', this.fontScale = 1, this.community = 'Andalucía', this.language = 'spanish', this.lockEnabled = true, this.lockMinutes = 10, this.lockOnBackground = true, this.backupBeforeLogout = true, this.scheduledBackups = false, this.backupFrequency = 'daily', this.backupKeepLatest = 10});
  final String navigation;
  final String calendar;
  final String notes;
  final int seedColor;
  final int backgroundColor;
  final int textColor;
  final String fontFamily;
  final double fontScale;
  final String community;
  final String language;
  final bool lockEnabled;
  final int lockMinutes;
  final bool lockOnBackground;
  final bool backupBeforeLogout;
  final bool scheduledBackups;
  final String backupFrequency;
  final int backupKeepLatest;

  AppPreferences copyWith({String? navigation, String? calendar, String? notes, int? seedColor, int? backgroundColor, int? textColor, String? fontFamily, double? fontScale, String? community, String? language, bool? lockEnabled, int? lockMinutes, bool? lockOnBackground, bool? backupBeforeLogout, bool? scheduledBackups, String? backupFrequency, int? backupKeepLatest}) => AppPreferences(navigation: navigation ?? this.navigation, calendar: calendar ?? this.calendar, notes: notes ?? this.notes, seedColor: seedColor ?? this.seedColor, backgroundColor: backgroundColor ?? this.backgroundColor, textColor: textColor ?? this.textColor, fontFamily: fontFamily ?? this.fontFamily, fontScale: fontScale ?? this.fontScale, community: community ?? this.community, language: language ?? this.language, lockEnabled: lockEnabled ?? this.lockEnabled, lockMinutes: lockMinutes ?? this.lockMinutes, lockOnBackground: lockOnBackground ?? this.lockOnBackground, backupBeforeLogout: backupBeforeLogout ?? this.backupBeforeLogout, scheduledBackups: scheduledBackups ?? this.scheduledBackups, backupFrequency: backupFrequency ?? this.backupFrequency, backupKeepLatest: backupKeepLatest ?? this.backupKeepLatest);
}

class OfficialTemplateRecord {
  const OfficialTemplateRecord({required this.id, required this.community, required this.category, required this.title, required this.path, required this.extension, this.verified = false, this.sourceUrl = ''});
  final String id;
  final String community;
  final String category;
  final String title;
  final String path;
  final String extension;
  final bool verified;
  final String sourceUrl;
}
