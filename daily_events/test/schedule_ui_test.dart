import 'package:daily_events/data/event_store.dart';
import 'package:daily_events/domain/event.dart';
import 'package:daily_events/domain/summary.dart';
import 'package:daily_events/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('跨天重叠可保存，取消与恢复更新占用时长', (tester) async {
    final day = dayOf(DateTime.now());
    final start = day.add(const Duration(minutes: 30));
    final end = day.add(const Duration(hours: 2));
    final event = Event(
      id: 'edit',
      title: '本日安排',
      date: day,
      start: start,
      end: end,
    );
    final yesterday = day.subtract(const Duration(days: 1));
    final overnight = Event(
      id: 'night',
      title: '夜间安排',
      date: yesterday,
      start: yesterday.add(const Duration(hours: 23)),
      end: day.add(const Duration(hours: 1)),
    );
    final store = MemoryEventStore([event, overnight]);
    expect(overnight.overlaps(overnight.end!, end), isFalse);
    expect(overnight.overlaps(start, end), isTrue);
    await tester.pumpWidget(DailyApp(store: store));
    Future<void> tap(String label) async {
      final target = find.text(label).first;
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle(const Duration(milliseconds: 300));
    }

    await tester.pumpAndSettle();
    await tap('本日安排');
    await tap('编辑');
    const hint = '与「夜间安排」时间重叠，仍可保存';
    expect(find.text(hint), findsOneWidget);
    await tap('取消此安排');
    expect(find.text(hint), findsNothing);
    await tap('保存');
    expect(find.text('已取消'), findsOneWidget);
    expect(summarizeDay(await store.loadEvents(), day).occupied.inMinutes, 60);
    await tap('编辑');
    await tap('取消此安排');
    expect(find.text(hint), findsOneWidget);
    await tap('保存');
    expect(summarizeDay(await store.loadEvents(), day).occupied.inMinutes, 120);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });
}
