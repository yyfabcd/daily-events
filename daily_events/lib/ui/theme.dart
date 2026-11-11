import 'package:flutter/material.dart';

// Water, water lilies and late-afternoon light: flat Monet-inspired fields.
const ink = Color(0xff293f3c);
const muted = Color(0xff4f6760);
const accent = Color(0xff426b60);
const paper = Color(0xfff2f5ee);
const line = Color(0xffc5d5c9);
const wash = Color(0xffeaf0e7);
const sage = Color(0xffdfe8dc);
const water = Color(0xffdfeae5);
const mist = Color(0xffe9efe7);
const reed = Color(0xffe3ece0);
const light = Color(0xfff0f3e8);

class ColorPanel extends StatelessWidget {
  const ColorPanel({
    super.key,
    required this.color,
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });
  final Color color;
  final Widget child;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color.withValues(alpha: .94),
      borderRadius: BorderRadius.circular(24),
    ),
    child: Padding(padding: padding, child: child),
  );
}

// Opaque slide: no fading text layers or snapshot cross-dissolve.
class DailyPageRoute<T> extends MaterialPageRoute<T> {
  DailyPageRoute({required super.builder});
  @override
  Duration get transitionDuration => const Duration(milliseconds: 200);
  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 170);
  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return SlideTransition(
      position: Tween(begin: const Offset(.06, 0), end: Offset.zero).animate(
        CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        ),
      ),
      child: Material(color: paper, child: child),
    );
  }
}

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
    backgroundColor: Colors.transparent,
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
    hintFadeDuration: Duration.zero,
    contentPadding: EdgeInsets.symmetric(vertical: 12),
    hintStyle: TextStyle(color: muted),
  ),
  snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  bottomSheetTheme: const BottomSheetThemeData(
    backgroundColor: paper,
    showDragHandle: true,
  ),
);
