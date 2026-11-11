// Visual QA only: fixtures are never inserted into the phone's records.
// Run from the app directory: flutter test tool/render_preview.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:daily_events/domain/event.dart';
import 'package:daily_events/data/event_store.dart';
import 'package:daily_events/ui/detail.dart';
import 'package:daily_events/ui/editor.dart';
import 'package:daily_events/ui/theme.dart';
import 'package:daily_events/ui/timeline.dart';
import 'package:daily_events/ui/time_picker.dart';
import 'package:daily_events/ui/background.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('render three reference pages', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final fontFile = File('C:/Windows/Fonts/msyh.ttc');
    final hasFont = await tester.runAsync(fontFile.exists) ?? false;
    if (hasFont) {
      await tester.runAsync(() async {
        final bytes = await fontFile.readAsBytes();
        await (FontLoader(
          'PreviewCJK',
        )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
      });
    }
    final icons = File(
      '${Directory.current.parent.path}/.tools/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
    );
    await tester.runAsync(() async {
      final bytes = await icons.readAsBytes();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    });
    final today = dayOf(DateTime.now());
    final tomorrow = DateTime(today.year, today.month, today.day + 1);
    final company = Event(
      id: 'company',
      title: '企业说明会',
      date: tomorrow,
      start: DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 10),
      end: DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 11),
      location: '线上参加',
      notes: '会议入口已保存在邮件里。\n\n准备一份自我介绍，了解岗位和后续投递时间。',
    );
    final events = [
      Event(
        id: 'lesson',
        title: '授课',
        date: today,
        start: DateTime(today.year, today.month, today.day, 9),
        end: DateTime(today.year, today.month, today.day, 10, 30),
        location: 'A 教室',
      ),
      Event(id: 'notes', title: '整理课堂笔记', date: today),
      Event(
        id: 'work',
        title: '打工',
        date: today,
        start: DateTime(today.year, today.month, today.day, 14),
        end: DateTime(today.year, today.month, today.day, 18),
        location: '咖啡店 · 车站南口',
      ),
      company,
      Event(id: 'a', title: '购买文具'),
      Event(id: 'b', title: '整理资料'),
    ];
    final output = Directory(
      '${Directory.current.parent.path}/.local/previews',
    );
    await tester.runAsync(() => output.create(recursive: true));
    final store = MemoryEventStore(events);
    final pages = <String, Widget>{
      'timeline': TimelinePage(store: store),
      'editor': EventEditor(
        store: store,
        event: Event(id: 'print', title: '打印简历', date: today),
      ),
      'detail': EventDetail(store: store, event: company),
      'time-picker': Scaffold(
        body: Center(
          child: TimeWheelPicker(
            initial: DateTime(today.year, today.month, today.day, 14, 30),
            title: '开始时间',
          ),
        ),
      ),
    };
    for (final page in pages.entries) {
      final key = GlobalKey();
      var theme = dailyTheme();
      if (hasFont) {
        theme = theme.copyWith(
          textTheme: theme.textTheme.apply(fontFamily: 'PreviewCJK'),
          appBarTheme: theme.appBarTheme.copyWith(
            titleTextStyle: theme.appBarTheme.titleTextStyle!.copyWith(
              fontFamily: 'PreviewCJK',
            ),
          ),
        );
      }
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: theme,
            locale: const Locale('zh', 'CN'),
            supportedLocales: const [Locale('zh', 'CN')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            initialRoute: '/preview',
            routes: {
              '/': (_) => const SizedBox(),
              '/preview': (_) => page.value,
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        for (final scene in MonetScene.values) {
          await precacheImage(
            MonetBackdrop.imageFor(scene),
            key.currentContext!,
          );
        }
      });
      await tester.pumpAndSettle();
      if (page.key == 'timeline') {
        tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .jumpTo(0);
        await tester.pump();
      }
      expect(tester.takeException(), isNull);
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('${output.path}/${page.key}.png')
            .writeAsBytes(data!.buffer.asUint8List());
        image.dispose();
      });
    }
    await tester.pumpWidget(const SizedBox());
  });
}
