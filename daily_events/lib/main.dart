import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'ui/theme.dart';
import 'ui/timeline.dart';

void main() => runApp(const DailyApp());

class DailyApp extends StatelessWidget {
  const DailyApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: '日常',
    debugShowCheckedModeBanner: false,
    locale: const Locale('zh', 'CN'),
    supportedLocales: const [Locale('zh', 'CN')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: dailyTheme(),
    home: const TimelinePage(),
  );
}
