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
}
