import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Khoj "Mato" palette — matches the design canvas (light) and BF-HomeDark (dark).
/// Colours are getters: they follow [K.dark], which the app sets from the Theme setting.
class K {
  K._();

  /// True while the dark theme is on (set in main.dart; the admin web portal stays light).
  static bool dark = false;

  // page background
  static Color get cream => dark ? const Color(0xFF17110E) : const Color(0xFFFBF7F1);
  // main text
  static Color get ink => dark ? const Color(0xFFF3EBE1) : const Color(0xFF2A1E17);
  // body text
  static Color get body => dark ? const Color(0xFFD9CBBE) : const Color(0xFF4A3B30);
  static Color get muted => dark ? const Color(0xFFBFAE9F) : const Color(0xFF6B5A4E);
  static Color get muted2 => dark ? const Color(0xFFA8978A) : const Color(0xFF8A776A);
  // brand red (buttons, icons, links)
  static Color get crimson => dark ? const Color(0xFFD9455E) : const Color(0xFFA3122A);
  // red text on soft red
  static Color get crimsonDark => dark ? const Color(0xFFF79BA9) : const Color(0xFF7E0D20);
  static Color get crimsonSoft => dark ? const Color(0xFF3A1F24) : const Color(0xFFF6E3E3);
  static Color get ochre => dark ? const Color(0xFFE2A54E) : const Color(0xFFC9822B);
  static Color get ochreLight => dark ? const Color(0xFFF2C27A) : const Color(0xFFF2C27A);
  static Color get ochreSoft => dark ? const Color(0xFF3A2A1A) : const Color(0xFFF7E9D4);
  static Color get ochreText => dark ? const Color(0xFFE2A54E) : const Color(0xFF7A4A12);
  static Color get green => dark ? const Color(0xFF7FD19B) : const Color(0xFF1E6B3A);
  static Color get greenSoft => dark ? const Color(0xFF1F3A27) : const Color(0xFFE3F1E7);
  static Color get blue => dark ? const Color(0xFF8DB8EA) : const Color(0xFF1F4E8C);
  static Color get blueSoft => dark ? const Color(0xFF1E2C3D) : const Color(0xFFE3EEF5);
  static Color get error => dark ? const Color(0xFFF08A7E) : const Color(0xFFB42318);
  static Color get errorSoft => dark ? const Color(0xFF3D1E1B) : const Color(0xFFFFF1F0);
  // borders
  static Color get line => dark ? const Color(0xFF3A2D26) : const Color(0xFFEFE5DA);
  // input borders
  static Color get line2 => dark ? const Color(0xFF43352C) : const Color(0xFFE2D5C6);
  // chips, placeholders
  static Color get chipBg => dark ? const Color(0xFF2E231D) : const Color(0xFFF1E8DE);
  // cards, sheets, inputs
  static Color get surface => dark ? const Color(0xFF231A16) : const Color(0xFFFFFFFF);
  // highlighted card (unread)
  static Color get surface2 => dark ? const Color(0xFF2A201B) : const Color(0xFFFFF8F3);
  // selected chip background
  // dark brand surface that stays dark in both themes (headers, selected chips, dark buttons)
  static Color get inkBg => dark ? const Color(0xFF2E231D) : const Color(0xFF2A1E17);
  static Color get selectSoft => dark ? const Color(0xFF3A1F24) : const Color(0xFFFBEDED);

  /// Always white (text and icons on red / dark buttons). Use [surface] for card backgrounds.
  static const white = Colors.white;

  static const r12 = BorderRadius.all(Radius.circular(12));
  static const r14 = BorderRadius.all(Radius.circular(14));
  static const r16 = BorderRadius.all(Radius.circular(16));
  static const r18 = BorderRadius.all(Radius.circular(18));

  static List<BoxShadow> shadow([double o = 0.08]) => [
        BoxShadow(
          color: (dark ? Colors.black : const Color(0xFF2A1E17)).withValues(alpha: dark ? o * 3 : o),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
      ];
}

ThemeData buildKhojTheme() {
  final brightness = K.dark ? Brightness.dark : Brightness.light;
  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: ColorScheme.fromSeed(
      seedColor: K.crimson,
      primary: K.crimson,
      onPrimary: Colors.white,
      secondary: K.ochre,
      surface: K.surface,
      onSurface: K.ink,
      error: K.error,
      brightness: brightness,
    ),
    scaffoldBackgroundColor: K.cream,
    canvasColor: K.cream,
    dividerColor: K.line,
    dialogTheme: DialogThemeData(backgroundColor: K.surface),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: K.cream, modalBackgroundColor: K.cream),
    popupMenuTheme: PopupMenuThemeData(color: K.surface),
    snackBarTheme: SnackBarThemeData(backgroundColor: K.dark ? K.surface2 : const Color(0xFF2A1E17)),
  );
  // Font by family name (works with both flutter/material and material_ui TextTheme types).
  final mukta = GoogleFonts.mukta().fontFamily;
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: mukta, bodyColor: K.ink, displayColor: K.ink),
    primaryTextTheme: base.primaryTextTheme.apply(fontFamily: mukta),
    splashFactory: InkRipple.splashFactory,
  );
}

/// Common text styles (Mukta comes from the theme).
class T {
  T._();
  static TextStyle get h1 => TextStyle(fontSize: 28, height: 1.1, fontWeight: FontWeight.w800, color: K.ink, letterSpacing: -0.3);
  static TextStyle get h2 => TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: K.ink);
  static TextStyle get h3 => TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: K.ink);
  static TextStyle get body => TextStyle(fontSize: 15, height: 1.45, color: K.body);
  static TextStyle get small => TextStyle(fontSize: 13, color: K.muted);
  static TextStyle get tiny => TextStyle(fontSize: 12, color: K.muted);
  static TextStyle get label => TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.6, color: K.muted);
  static TextStyle get price => TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: K.crimson);
}
