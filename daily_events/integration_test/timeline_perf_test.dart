import 'package:daily_events/data/sqlite_event_store.dart';
import 'package:daily_events/domain/event.dart';
import 'package:daily_events/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sqflite/sqflite.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('半年时间线的启动、滚动、搜索、跳转和历史编辑', (tester) async {
    Future<void> enter(Finder field, String value) async {
      final text = find.descendant(
        of: field,
        matching: find.byType(EditableText),
      );
      tester
          .state<EditableTextState>(text)
          .updateEditingValue(
            TextEditingValue(
              text: value,
              selection: TextSelection.collapsed(offset: value.length),
            ),
          );
      await tester.pumpAndSettle();
    }

    final root = await getDatabasesPath();
    expect(root, contains('dev.local.daily_events.storage_test'));
    final path = '$root/perf-${DateTime.now().microsecondsSinceEpoch}.db';
    var store = await SqliteEventStore.open(path: path);
    final today = dayOf(DateTime.now());
    final first = today.subtract(const Duration(days: 179));
    const oldest = '历史记录 0-0';
    try {
      for (var i = 0; i < 180; i++) {
        final date = DateTime(first.year, first.month, first.day + i);
        for (var j = 0; j < 3; j++) {
          await store.saveEvent(
            Event(
              id: '$i-$j',
              title: '历史记录 $i-$j',
              date: date,
              start: date.add(Duration(hours: 9 + j)),
            ),
            draftKey: 'new',
          );
        }
      }
      await store.close();
      final times = <String, int>{};
      final sw = Stopwatch()..start();
      store = await SqliteEventStore.open(path: path);
      await tester.pumpWidget(DailyApp(store: store));
      final fab = find.byType(FloatingActionButton);
      final deadline = DateTime.now().add(const Duration(seconds: 30));
      while ((fab.evaluate().isEmpty ||
              tester.widget<FloatingActionButton>(fab).onPressed == null) &&
          DateTime.now().isBefore(deadline)) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(tester.widget<FloatingActionButton>(fab).onPressed, isNotNull);
      await tester.pumpAndSettle();
      times['firstTimelineMs'] = sw.elapsedMilliseconds;
      final scroll = find.byType(SingleChildScrollView).first;
      await binding.watchPerformance(() async {
        await tester.fling(scroll, const Offset(0, 450), 1000);
        await tester.pumpAndSettle();
      }, reportKey: 'scroll');
      sw.reset();
      await tester.tap(find.text('回到现在'));
      await tester.pumpAndSettle();
      times['nowMs'] = sw.elapsedMilliseconds;
      debugPrint('TIMELINE_LOAD $times');
      await tester.tap(find.byTooltip('搜索事件'));
      await tester.pumpAndSettle();
      sw.reset();
      await enter(find.byType(TextField), oldest);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ListTile, oldest), findsOneWidget);
      times['searchMs'] = sw.elapsedMilliseconds;
      await tester.tap(find.widgetWithText(ListTile, oldest));
      await tester.pumpAndSettle();
      await tester.tap(find.text('编辑'));
      await tester.pumpAndSettle();
      await enter(find.byKey(const ValueKey('event-title')), '历史记录已编辑');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect((await store.loadEvents()).first.title, '历史记录已编辑');
      await tester.tap(find.byType(BackButton).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('更多'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('跳转日期'));
      await tester.pumpAndSettle();
      final picker = find.byType(DatePickerDialog);
      final locale = MaterialLocalizations.of(tester.element(picker));
      await tester.tap(find.byTooltip(locale.inputDateModeButtonLabel));
      await tester.pumpAndSettle();
      await enter(find.byType(TextField), locale.formatCompactDate(first));
      await tester.tap(find.text(locale.okButtonLabel));
      await tester.pumpAndSettle();
      expect(find.text('历史记录已编辑').hitTestable(), findsOneWidget);
      final frames = binding.reportData?['scroll'];
      debugPrint('TIMELINE_BENCH $times scroll=$frames');
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    } finally {
      await store.close();
      await deleteDatabase(path);
    }
  }, timeout: const Timeout(Duration(minutes: 5)));
}
