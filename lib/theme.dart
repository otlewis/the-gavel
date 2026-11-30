import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// The Gavel's paper palette (from the design's OKLCH tokens). Neutral and
/// accent steps run dark (100) to light (900), as on the design's light ground.
abstract final class P {
  static const bg = Color(0xFFF6EFE1);
  static const surface = Color(0xFFFDFAF1);
  static const text = Color(0xFF281C13);
  static const divider = Color(0x2E281C13);
  static const n100 = Color(0xFF221811);
  static const n200 = Color(0xFF362C24);
  static const n300 = Color(0xFF483E35);
  static const n400 = Color(0xFF5D534A);
  static const n500 = Color(0xFF746A60);
  static const n600 = Color(0xFF948A7F);
  static const n700 = Color(0xFFC1B5A6);
  static const n800 = Color(0xFFDDD3C2);
  static const n900 = Color(0xFFEBE4D6);
  static const accent = Color(0xFF534099);
  static const a200 = Color(0xFF2E215C);
  static const a300 = Color(0xFF40307A);
  static const a600 = Color(0xFF7064B3);
  static const a700 = Color(0xFFA9A4D5);
  static const a800 = Color(0xFFD3D1EE);
  static const a900 = Color(0xFFE7E6F8);
  static const scarlet = Color(0xFFC92324);
  static const s300 = Color(0xFF9E1618);
  static const s600 = Color(0xFFE15A50);
  static const s800 = Color(0xFFF7CCC6);
  static const s900 = Color(0xFFFCE5E2);
  static const aff = Color(0xFF067132);
  static const neg = Color(0xFFC2181D);
  static const affBar = Color(0xFF298646);
  static const negBar = Color(0xFFC9302D);
  static const glow1 = Color(0xFFFEFAEF);
  static const glow2 = Color(0xFFF1E2CF);

  /// Initials circles, picked by who the person is.
  static const avatars = [a700, n700, Color(0xFFAFACD0), s600, Color(0xFF75B683), Color(0xFFE0B771), Color(0xFF6EAECD)];
  static Color avatarFor(String id) => avatars[id.hashCode.abs() % avatars.length];

  static const radius = 8.0;
  static const radiusLg = 14.0;

  static const shadowSm = [
    BoxShadow(color: Color(0x1F3A2A1A), spreadRadius: 1),
    BoxShadow(color: Color(0x243A2A1A), offset: Offset(0, 1), blurRadius: 2),
  ];
  static const shadowMd = [
    BoxShadow(color: Color(0x243A2A1A), spreadRadius: 1),
    BoxShadow(color: Color(0x2E3A2A1A), offset: Offset(0, 6), blurRadius: 16),
  ];
}

/// Headings in Libre Caslon, body in Source Serif, labels and buttons in Plex Mono.
TextStyle heading(double size, {Color color = P.text}) =>
    GoogleFonts.libreCaslonText(fontSize: size, height: 1.12, letterSpacing: -size * 0.01, color: color);
TextStyle body(double size, {Color color = P.text, FontWeight weight = FontWeight.w400, double? height}) =>
    GoogleFonts.sourceSerif4(fontSize: size, color: color, fontWeight: weight, height: height);
TextStyle mono(double size, {Color color = P.text, double spacing = 0.1, FontWeight weight = FontWeight.w400}) =>
    GoogleFonts.ibmPlexMono(fontSize: size, color: color, letterSpacing: spacing, fontWeight: weight);

ThemeData gavelTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: P.bg,
    colorScheme: ColorScheme.fromSeed(
      seedColor: P.accent,
      brightness: Brightness.light,
    ).copyWith(primary: P.accent, surface: P.surface, onSurface: P.text, error: P.s300),
    dividerColor: P.divider,
    splashFactory: InkRipple.splashFactory,
  );
  final field = OutlineInputBorder(
    borderRadius: BorderRadius.circular(P.radius),
    borderSide: const BorderSide(color: P.divider),
  );
  return base.copyWith(
    textTheme: GoogleFonts.sourceSerif4TextTheme(base.textTheme).apply(bodyColor: P.text, displayColor: P.text),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: P.surface,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      hintStyle: body(14, color: P.n600),
      errorStyle: body(12, color: P.s300),
      border: field,
      enabledBorder: field,
      focusedBorder: field.copyWith(borderSide: const BorderSide(color: P.accent)),
      errorBorder: field.copyWith(borderSide: const BorderSide(color: P.s300)),
      focusedErrorBorder: field.copyWith(borderSide: const BorderSide(color: P.s300)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: P.surface,
      contentTextStyle: body(13),
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(P.radius)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: P.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(P.radiusLg))),
    ),
    datePickerTheme: const DatePickerThemeData(backgroundColor: P.surface, surfaceTintColor: Colors.transparent),
    timePickerTheme: const TimePickerThemeData(backgroundColor: P.surface),
    dialogTheme: const DialogThemeData(backgroundColor: P.surface, surfaceTintColor: Colors.transparent),
  );
}
