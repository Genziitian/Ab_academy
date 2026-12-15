import 'package:flutter/material.dart';

/// Calm, paper-and-ink palette: warm grey page, white panels, near-black
/// ink for actions, one warm accent for marks.
abstract final class C {
  static const canvas = Color(0xFFF3F2EE);
  static const panel = Color(0xFFFFFFFF);
  static const rule = Color(0xFFE3E0D8);
  static const ink = Color(0xFF171511);
  static const ink2 = Color(0xFF55514A);
  static const ink3 = Color(0xFF85807A);
  static const accent = Color(0xFFD4622A);
  static const accentSoft = Color(0xFFFBEEE5);
  static const success = Color(0xFF2C7A4B);
  static const successSoft = Color(0xFFE5F1E9);
  static const error = Color(0xFFB42318);
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: C.ink,
      primary: C.ink,
      onPrimary: Colors.white,
      surface: C.canvas,
      error: C.error,
    ),
    scaffoldBackgroundColor: C.canvas,
  );
  return base.copyWith(
    appBarTheme: const AppBarTheme(
      backgroundColor: C.canvas,
      foregroundColor: C.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: C.ink),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: C.ink,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: C.ink,
        minimumSize: const Size.fromHeight(50),
        side: const BorderSide(color: C.rule),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: C.panel,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: C.rule),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: C.rule),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

/// A white panel with a hairline border.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: C.panel,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: C.rule),
    ),
    child: child,
  );
}

void snack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
