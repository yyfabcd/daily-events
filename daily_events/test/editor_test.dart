import 'package:daily_events/main.dart';
import 'package:daily_events/domain/event.dart';
import 'package:daily_events/ui/editor.dart';
import 'package:daily_events/data/event_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('改期保留开始时刻和跨天结束关系', (tester) async {
    Event? saved;
    final original = Event(
      id: 'move',
      title: '跨天安排',
      date: DateTime(2026, 11, 11),
      start: DateTime(2026, 11, 11, 23),
      end: DateTime(2026, 11, 12, 1),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                saved = await Navigator.of(context).push<Event>(
                  MaterialPageRoute(
                    builder: (_) => EventEditor(
                      store: MemoryEventStore([original]),
                      event: original,
                    ),
                  ),
                );
              },
              child: const Text('打开编辑'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开编辑'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2026/11/11'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('12'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(saved!.start, DateTime(2026, 11, 12, 23));
    expect(saved!.end, DateTime(2026, 11, 13, 1));
  });
  testWidgets('只填标题保存，可打开详情并编辑，返回不提交', (tester) async {
    await tester.pumpWidget(DailyApp(store: MemoryEventStore()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('新增事件'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('请输入事件名称'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, '打印简历');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('打印简历'));
    await tester.pumpAndSettle();
    expect(find.text('暂无备注'), findsOneWidget);
    await tester.tap(find.text('编辑'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '未提交修改');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('打印简历'), findsOneWidget);
    expect(find.text('未提交修改'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
