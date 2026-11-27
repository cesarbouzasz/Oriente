import 'package:flutter/material.dart';

enum AppLanguage { spanish, galician, english, portuguese, french, italian, german, chinese }

class LanguageOption {
  const LanguageOption(this.language, this.name, this.nativeName, this.flag);
  final AppLanguage language;
  final String name;
  final String nativeName;
  final String flag;
}

class AppLanguages {
  static const options = <LanguageOption>[
    LanguageOption(AppLanguage.spanish, 'Spanish', 'Español', '🇪🇸'),
    LanguageOption(AppLanguage.galician, 'Galician', 'Galego', 'Galicia'),
    LanguageOption(AppLanguage.english, 'English', 'English', '🇬🇧'),
    LanguageOption(AppLanguage.portuguese, 'Portuguese', 'Português', '🇵🇹'),
    LanguageOption(AppLanguage.french, 'French', 'Français', '🇫🇷'),
    LanguageOption(AppLanguage.italian, 'Italian', 'Italiano', '🇮🇹'),
    LanguageOption(AppLanguage.german, 'German', 'Deutsch', '🇩🇪'),
    LanguageOption(AppLanguage.chinese, 'Chinese', '中文', '🇨🇳'),
  ];
  static AppLanguage fromCode(String value) => AppLanguage.values.firstWhere((item) => item.name == value, orElse: () => AppLanguage.spanish);
}

class AppStrings {
  AppStrings(this.language);
  final AppLanguage language;
  static const _es = {'app': 'Cercano Oriente', 'search': 'Buscar', 'attention': 'Atención directa', 'evaluation': 'Evaluación', 'coordination': 'Coordinación', 'centers': 'Centros', 'settings': 'Configuración', 'design': 'Configuración de Diseño y Estilo', 'designSubtitle': 'Personaliza la apariencia y el diseño de tu aplicación', 'language': 'Idioma', 'navigation': 'Navegación', 'calendar': 'Calendario', 'notes': 'Notas', 'preview': 'Vista previa', 'save': 'Guardar cambios'};
  String get(String key) => _es[key] ?? key;
}

class LanguageFlag extends StatelessWidget {
  const LanguageFlag({required this.language, super.key});
  final AppLanguage language;
  @override
  Widget build(BuildContext context) {
    if (language == AppLanguage.galician) {
      return SizedBox(width: 30, height: 20, child: DecoratedBox(decoration: const BoxDecoration(color: Colors.white), child: CustomPaint(painter: _GaliciaFlagPainter())));
    }
    return Text(AppLanguages.options.firstWhere((item) => item.language == language).flag, style: const TextStyle(fontSize: 22));
  }
}

class _GaliciaFlagPainter extends CustomPainter {
  const _GaliciaFlagPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final stripe = Paint()..color = const Color(0xff2b5ca8);
    final path = Path()..moveTo(0, size.height * .35)..lineTo(size.width, 0)..lineTo(size.width, size.height * .28)..lineTo(0, size.height * .63)..close();
    canvas.drawPath(path, stripe);
    final cross = Paint()..color = const Color(0xffb99132)..strokeWidth = 1.4..style = PaintingStyle.stroke;
    canvas.drawLine(const Offset(14, 5), const Offset(14, 16), cross); canvas.drawLine(const Offset(9, 10), const Offset(19, 10), cross);
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
