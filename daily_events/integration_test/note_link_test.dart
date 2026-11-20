import 'package:daily_events/data/event_store.dart';
import 'package:daily_events/domain/event.dart';
import 'package:daily_events/ui/detail.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('详情点击网址并从浏览器返回', (tester) async {
    const url = 'https://example.org/';
    final event = Event(id: 'link-test', title: '网址验证', notes: url);
    await tester.pumpWidget(
      MaterialApp(
        home: EventDetail(event: event, store: MemoryEventStore([event])),
      ),
    );
    await tester.pumpAndSettle();
    final link = find.text(url, findRichText: true).first;
    await tester.ensureVisible(link);
    await tester.tapAt(tester.getTopLeft(link) + const Offset(18, 12));
    final deadline = DateTime.now().add(const Duration(minutes: 2));
    while (binding.lifecycleState == AppLifecycleState.resumed &&
        DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
    expect(binding.lifecycleState, isNot(AppLifecycleState.resumed));
    while (binding.lifecycleState != AppLifecycleState.resumed &&
        DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
    expect(binding.lifecycleState, AppLifecycleState.resumed);
    expect(find.text('网址验证'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
