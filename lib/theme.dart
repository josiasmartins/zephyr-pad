import 'package:material_ui/material_ui.dart';

abstract final class Z {
  static const bg0 = Color(0xFF070A12);
  static const bg1 = Color(0xFF111A2E);
  static const surface = Color(0xFF141C30);
  static const stroke = Color(0x1AFFFFFF);
  static const cyan = Color(0xFF4DE1FF);
  static const violet = Color(0xFF8B7BFF);
  static const text = Color(0xFFE8EEFF);
  static const muted = Color(0xFF8A96B4);
  static const a = Color(0xFF4ADE80);
  static const b = Color(0xFFFF5C6C);
  static const x = Color(0xFF5AA9FF);
  static const y = Color(0xFFFFD25A);

  static const bgGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [bg1, bg0],
  );
  static const accentGradient = LinearGradient(colors: [cyan, violet]);

  static ThemeData theme() => ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: bg0,
        colorScheme: const ColorScheme.dark(primary: cyan, secondary: violet, surface: surface),
        fontFamily: 'Roboto',
        splashFactory: NoSplash.splashFactory,
      );
}
