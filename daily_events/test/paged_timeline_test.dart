import 'package:daily_events/data/event_store.dart';
import 'package:daily_events/domain/event.dart';
import 'package:daily_events/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('分段浏览可以到达最早和最晚日期，回到现在恢复今天', (tester) async {
    final now = DateTime.now();
    final store = MemoryEventStore([
      for (var i = -20; i <= 20; i++)
        Event(
          id: '$i',
          title: '事项 $i',
          date: DateTime(now.year, now.month, now.day + i),
        ),
    ]);
    await tester.pumpWidget(DailyApp(store: store));
    await tester.pumpAndSettle();
    expect(find.text('事项 0'), findsOneWidget);
    expect(find.text('事项 -20'), findsNothing);
    Future<void> page(String button) async {
      final target = find.text(button);
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    for (var i = 0; i < 5 && find.text('事项 -20').evaluate().isEmpty; i++) {
      await page('查看更早的安排');
    }
    expect(find.text('事项 -20'), findsOneWidget);
    expect(find.text('查看更早的安排'), findsNothing);
    for (var i = 0; i < 7 && find.text('事项 20').evaluate().isEmpty; i++) {
      await page('查看后续安排');
    }
    expect(find.text('事项 20'), findsOneWidget);
    expect(find.text('查看后续安排'), findsNothing);
    await page('回到现在');
    expect(find.text('事项 0'), findsOneWidget);
    expect(find.text('事项 20'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
