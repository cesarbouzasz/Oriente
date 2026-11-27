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
  Widget build(BuildContext context) => SizedBox(width: 32, height: 21, child: DecoratedBox(decoration: BoxDecoration(border: Border.all(color: Colors.black12), borderRadius: BorderRadius.circular(2)), child: CustomPaint(painter: _FlagPainter(language))));
}

class _FlagPainter extends CustomPainter {
  const _FlagPainter(this.language);
  final AppLanguage language;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final fill = Paint()..style = PaintingStyle.fill;
    void band(Color color, double top, double bottom) { fill.color = color; canvas.drawRect(Rect.fromLTRB(0, size.height * top, size.width, size.height * bottom), fill); }
    switch (language) {
      case AppLanguage.spanish: band(const Color(0xffc60b1e), 0, .25); band(const Color(0xffffc400), .25, .75); band(const Color(0xffc60b1e), .75, 1); break;
      case AppLanguage.galician:
        fill.color = Colors.white; canvas.drawRect(rect, fill); fill.color = const Color(0xff2b5ca8);
        final path = Path()..moveTo(0, 0)..lineTo(size.width, size.height * .72)..lineTo(size.width, size.height)..lineTo(0, size.height * .28)..close(); canvas.drawPath(path, fill);
        break;
      case AppLanguage.english:
        fill.color = const Color(0xff123b8e); canvas.drawRect(rect, fill); final white = Paint()..color = Colors.white..strokeWidth = 5; final red = Paint()..color = const Color(0xffcf142b)..strokeWidth = 2; canvas.drawLine(Offset(0, 0), Offset(size.width, size.height), white); canvas.drawLine(Offset(size.width, 0), Offset(0, size.height), white); canvas.drawLine(Offset(0, 0), Offset(size.width, size.height), red); canvas.drawLine(Offset(size.width, 0), Offset(0, size.height), red); canvas.drawLine(Offset(size.width / 2, 0), Offset(size.width / 2, size.height), white); canvas.drawLine(Offset(0, size.height / 2), Offset(size.width, size.height / 2), white); canvas.drawLine(Offset(size.width / 2, 0), Offset(size.width / 2, size.height), red); canvas.drawLine(Offset(0, size.height / 2), Offset(size.width, size.height / 2), red); break;
      case AppLanguage.portuguese: fill.color = const Color(0xff046a38); canvas.drawRect(Rect.fromLTWH(0, 0, size.width * .4, size.height), fill); fill.color = const Color(0xffda291c); canvas.drawRect(Rect.fromLTWH(size.width * .4, 0, size.width * .6, size.height), fill); break;
      case AppLanguage.french: fill.color = const Color(0xff0055a4); canvas.drawRect(Rect.fromLTWH(0, 0, size.width / 3, size.height), fill); fill.color = Colors.white; canvas.drawRect(Rect.fromLTWH(size.width / 3, 0, size.width / 3, size.height), fill); fill.color = const Color(0xffef4135); canvas.drawRect(Rect.fromLTWH(size.width * 2 / 3, 0, size.width / 3, size.height), fill); break;
      case AppLanguage.italian: fill.color = const Color(0xff009246); canvas.drawRect(Rect.fromLTWH(0, 0, size.width / 3, size.height), fill); fill.color = Colors.white; canvas.drawRect(Rect.fromLTWH(size.width / 3, 0, size.width / 3, size.height), fill); fill.color = const Color(0xffce2b37); canvas.drawRect(Rect.fromLTWH(size.width * 2 / 3, 0, size.width / 3, size.height), fill); break;
      case AppLanguage.german: band(Colors.black, 0, 1 / 3); band(const Color(0xffdd0000), 1 / 3, 2 / 3); band(const Color(0xffffce00), 2 / 3, 1); break;
      case AppLanguage.chinese: fill.color = const Color(0xffde2910); canvas.drawRect(rect, fill); fill.color = const Color(0xffffde00); canvas.drawCircle(const Offset(7, 6), 3, fill); break;
    }
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
