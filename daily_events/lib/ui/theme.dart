import 'package:flutter/material.dart';

const ink = Color(0xff26312c);
const muted = Color(0xff6d7972);
const accent = Color(0xff3c6653);
const paper = Color(0xfff8faf8);
const line = Color(0xffdce3dd);
const wash = Color(0xffedf1ec);

ThemeData dailyTheme() => ThemeData(
  useMaterial3: true,
  colorScheme: const ColorScheme.light(
    primary: accent,
    onPrimary: Colors.white,
    secondary: accent,
    surface: paper,
    onSurface: ink,
    onSurfaceVariant: muted,
    outline: muted,
    outlineVariant: line,
    primaryContainer: wash,
  ),
  scaffoldBackgroundColor: paper,
  textTheme: const TextTheme(
    headlineMedium: TextStyle(
      fontSize: 26,
      fontWeight: FontWeight.w500,
      color: ink,
      height: 1.35,
    ),
    titleLarge: TextStyle(
      fontSize: 26,
      fontWeight: FontWeight.w500,
      color: ink,
    ),
    titleMedium: TextStyle(
      fontSize: 18,
      fontWeight: FontWeight.w500,
      color: ink,
    ),
    bodyLarge: TextStyle(fontSize: 16, color: ink, height: 1.5),
    bodyMedium: TextStyle(fontSize: 14, color: ink, height: 1.5),
    bodySmall: TextStyle(fontSize: 12, color: muted, height: 1.5),
  ),
  appBarTheme: const AppBarTheme(
    backgroundColor: paper,
    foregroundColor: ink,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    centerTitle: true,
    titleTextStyle: TextStyle(fontSize: 14, color: ink),
  ),
  dividerTheme: const DividerThemeData(color: line, thickness: 1, space: 1),
  floatingActionButtonTheme: const FloatingActionButtonThemeData(
    backgroundColor: accent,
    foregroundColor: Colors.white,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(18)),
    ),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: accent,
      foregroundColor: Colors.white,
      minimumSize: const Size(60, 48),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  ),
  inputDecorationTheme: const InputDecorationTheme(
    border: InputBorder.none,
    enabledBorder: InputBorder.none,
    focusedBorder: InputBorder.none,
    contentPadding: EdgeInsets.symmetric(vertical: 12),
    hintStyle: TextStyle(color: muted),
  ),
  snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  bottomSheetTheme: const BottomSheetThemeData(
    backgroundColor: paper,
    showDragHandle: true,
  ),
);
