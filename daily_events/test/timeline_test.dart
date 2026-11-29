import 'package:daily_events/domain/event.dart';
import 'package:daily_events/data/event_store.dart';
import 'package:daily_events/ui/timeline.dart';
import 'package:daily_events/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('直接编辑备注，保存后详情与首页共享同一记录', (tester) async {
    final event = Event(
      id: 'notes-flow',
      title: '说明会',
      date: DateTime.now(),
      notes: '原备注',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: dailyTheme(),
        home: TimelinePage(store: MemoryEventStore([event])),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('说明会'));
    await tester.tap(find.text('说明会'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('编辑备注'));
    await tester.pumpAndSettle();
    final notes = find.byType(TextFormField).last;
    expect(
      tester
          .widget<TextField>(
            find.descendant(of: notes, matching: find.byType(TextField)),
          )
          .focusNode!
          .hasFocus,
      isTrue,
    );
    await tester.enterText(notes, '新备注\n第二行');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('新备注\n第二行'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('说明会'));
    await tester.tap(find.text('说明会'));
    await tester.pumpAndSettle();
    expect(find.text('新备注\n第二行'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('尚未安排入口和备注搜索可打开同一事件', (tester) async {
    final event = Event(id: 'undated', title: '整理资料', notes: '入口链接');
    await tester.pumpWidget(
      MaterialApp(
        theme: dailyTheme(),
        home: TimelinePage(store: MemoryEventStore([event])),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('尚未安排  1'));
    await tester.pumpAndSettle();
    expect(find.text('整理资料'), findsOneWidget);
    await tester.tap(find.byTooltip('搜索事件'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '入口');
    await tester.pumpAndSettle();
    await tester.tap(find.text('整理资料'));
    await tester.pumpAndSettle();
    expect(find.text('入口链接'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('小屏大字体的首页和详情不发生布局溢出', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final event = Event(
      id: 'long',
      title: '准备企业说明会的自我介绍与资料',
      date: DateTime.now(),
      location: '线上参与',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: dailyTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: TimelinePage(store: MemoryEventStore([event])),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text(event.title));
    await tester.tap(find.text(event.title));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('时间显示在首页卡片左端，未定时间显示未定', (tester) async {
    final today = dayOf(DateTime.now());
    final timed = Event(
      id: 'timed',
      title: '早会',
      date: today,
      start: today.add(const Duration(hours: 9, minutes: 30)),
      end: today.add(const Duration(hours: 11)),
      location: '302室',
    );
    final untimed = Event(id: 'untimed', title: '买牛奶', date: today);
    await tester.pumpWidget(
      MaterialApp(
        theme: dailyTheme(),
        home: TimelinePage(store: MemoryEventStore([timed, untimed])),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('09:30'), findsOneWidget);
    expect(find.text('11:00'), findsOneWidget);
    expect(find.text('未定'), findsOneWidget);
    expect(find.textContaining('302室'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('09:30')).dx,
      lessThan(tester.getTopLeft(find.text('早会')).dx),
    );
    expect(
      tester.getTopLeft(find.text('未定')).dx,
      lessThan(tester.getTopLeft(find.text('买牛奶')).dx),
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('非昨今明日的日期标题不重复显示日期', (tester) async {
    final target = dayOf(DateTime.now()).add(const Duration(days: 3));
    final event = Event(id: 'future', title: '三天后', date: target);
    await tester.pumpWidget(
      MaterialApp(
        theme: dailyTheme(),
        home: TimelinePage(store: MemoryEventStore([event])),
      ),
    );
    await tester.pumpAndSettle();

    final dateText = '${target.month} 月 ${target.day} 日';
    expect(find.text(dateText), findsOneWidget);
    expect(find.textContaining(dateText), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
