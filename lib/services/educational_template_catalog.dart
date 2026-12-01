class EducationalTemplateField {
  const EducationalTemplateField({required this.key, required this.label, this.type = 'text', this.required = false});
  final String key;
  final String label;
  final String type;
  final bool required;
}

class EducationalTemplate {
  const EducationalTemplate({required this.community, required this.category, required this.title, required this.description, required this.validation, required this.fields});
  final String community;
  final String category;
  final String title;
  final String description;
  final String validation;
  final List<EducationalTemplateField> fields;
}

class EducationalTemplateCatalog {
  static const communities = [
    'Andalucía',
    'Aragón',
    'Asturias',
    'Illes Balears',
    'Canarias',
    'Cantabria',
    'Castilla-La Mancha',
    'Castilla y León',
    'Cataluña',
    'Comunitat Valenciana',
    'Extremadura',
    'Galicia',
    'La Rioja',
    'Madrid',
    'Murcia',
    'Navarra',
    'País Vasco',
    'Ceuta',
    'Melilla',
  ];

  static const _identity = <EducationalTemplateField>[
    EducationalTemplateField(key: 'student_id', label: 'ID único de la persona', required: true),
    EducationalTemplateField(key: 'student_name', label: 'Nombre y apellidos', required: true),
    EducationalTemplateField(key: 'birth_date', label: 'Fecha de nacimiento', type: 'date'),
    EducationalTemplateField(key: 'center_name', label: 'Centro educativo', required: true),
    EducationalTemplateField(key: 'course_group', label: 'Curso y grupo'),
    EducationalTemplateField(key: 'academic_year', label: 'Curso académico', required: true),
    EducationalTemplateField(key: 'legal_guardians', label: 'Tutores legales y contacto', type: 'multiline'),
  ];

  static const _professional = <EducationalTemplateField>[
    EducationalTemplateField(key: 'orientator_name', label: 'Profesional responsable', required: true),
    EducationalTemplateField(key: 'orientator_role', label: 'Cargo o especialidad'),
    EducationalTemplateField(key: 'report_date', label: 'Fecha del documento', type: 'date', required: true),
    EducationalTemplateField(key: 'confidentiality', label: 'Nivel de confidencialidad'),
    EducationalTemplateField(key: 'orientator_text', label: 'Valoración y texto del orientador', type: 'multiline'),
  ];

  static const _reportFields = <EducationalTemplateField>[
    ..._identity,
    ..._professional,
    EducationalTemplateField(key: 'reason_for_referral', label: 'Motivo de la demanda', type: 'multiline', required: true),
    EducationalTemplateField(key: 'background', label: 'Antecedentes relevantes', type: 'multiline'),
    EducationalTemplateField(key: 'assessment_process', label: 'Procedimiento e instrumentos de evaluación', type: 'multiline'),
    EducationalTemplateField(key: 'development_learning', label: 'Desarrollo, aprendizaje y competencia curricular', type: 'multiline'),
    EducationalTemplateField(key: 'strengths_needs', label: 'Fortalezas y necesidades específicas', type: 'multiline'),
    EducationalTemplateField(key: 'educational_response', label: 'Propuesta de respuesta educativa', type: 'multiline'),
    EducationalTemplateField(key: 'follow_up', label: 'Seguimiento y revisión', type: 'multiline'),
  ];

  static const _schoolingFields = <EducationalTemplateField>[
    ..._identity,
    ..._professional,
    EducationalTemplateField(key: 'schooling_history', label: 'Historia escolar', type: 'multiline'),
    EducationalTemplateField(key: 'special_needs', label: 'Necesidades educativas identificadas', type: 'multiline', required: true),
    EducationalTemplateField(key: 'proposed_schooling', label: 'Propuesta de escolarización', required: true),
    EducationalTemplateField(key: 'support_resources', label: 'Recursos y apoyos necesarios', type: 'multiline'),
    EducationalTemplateField(key: 'family_agreement', label: 'Información y opinión de la familia', type: 'multiline'),
    EducationalTemplateField(key: 'review_conditions', label: 'Condiciones de revisión', type: 'multiline'),
  ];

  static const _adaptationFields = <EducationalTemplateField>[
    ..._identity,
    ..._professional,
    EducationalTemplateField(key: 'curricular_reference', label: 'Referente curricular'),
    EducationalTemplateField(key: 'current_competence', label: 'Nivel de competencia actual', type: 'multiline', required: true),
    EducationalTemplateField(key: 'objectives', label: 'Objetivos priorizados', type: 'multiline', required: true),
    EducationalTemplateField(key: 'contents', label: 'Contenidos y saberes básicos', type: 'multiline'),
    EducationalTemplateField(key: 'methodology', label: 'Metodología, accesibilidad y materiales', type: 'multiline'),
    EducationalTemplateField(key: 'evaluation_criteria', label: 'Criterios e instrumentos de evaluación', type: 'multiline'),
    EducationalTemplateField(key: 'coordination', label: 'Coordinación con familia y profesionales', type: 'multiline'),
  ];

  static const _workPlanFields = <EducationalTemplateField>[
    ..._professional,
    EducationalTemplateField(key: 'academic_year', label: 'Curso académico', required: true),
    EducationalTemplateField(key: 'priorities', label: 'Prioridades de orientación', type: 'multiline', required: true),
    EducationalTemplateField(key: 'actions', label: 'Actuaciones planificadas', type: 'multiline', required: true),
    EducationalTemplateField(key: 'schedule', label: 'Calendario y responsables', type: 'multiline'),
    EducationalTemplateField(key: 'coordination_spaces', label: 'Espacios de coordinación', type: 'multiline'),
    EducationalTemplateField(key: 'indicators', label: 'Indicadores de seguimiento', type: 'multiline'),
    EducationalTemplateField(key: 'annual_evaluation', label: 'Evaluación del plan', type: 'multiline'),
  ];

  static List<EducationalTemplate> forCommunity(String community) => [
        EducationalTemplate(community: community, category: 'Informe', title: 'Informe psicopedagógico — $community', description: 'Esquema de trabajo para valoración psicopedagógica individual.', validation: 'No es un modelo oficial: comprobar la versión y campos exigidos por la administración educativa.', fields: _reportFields),
        EducationalTemplate(community: community, category: 'Dictamen', title: 'Dictamen de escolarización — $community', description: 'Esquema de trabajo para propuesta y revisión de escolarización.', validation: 'Revisar normativa, anexos, firmas y procedimiento autonómico antes de emitirlo.', fields: _schoolingFields),
        EducationalTemplate(community: community, category: 'Adaptación', title: 'ACIS / adaptación curricular — $community', description: 'Ficha estructurada de adaptación curricular individualizada significativa o no significativa.', validation: 'Confirmar terminología, competencias, anexos y formato del centro.', fields: _adaptationFields),
        EducationalTemplate(community: community, category: 'Plan', title: 'Plan de trabajo del orientador — $community', description: 'Plan anual de actuaciones, coordinación, seguimiento e indicadores.', validation: 'Revisar curso académico, instrucciones de inicio y requisitos de inspección.', fields: _workPlanFields),
      ];
}
