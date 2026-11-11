import 'package:daily_events/data/event_store.dart';
import 'package:daily_events/domain/event.dart';
import 'package:daily_events/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class DeleteFailureStore extends MemoryEventStore {
  DeleteFailureStore(super.events);
  @override
  Future<EventDeletion> deleteEvent(String id) async =>
      throw StateError('injected');
}

class UndoFailureStore extends MemoryEventStore {
  UndoFailureStore(super.events);
  bool fail = true;
  @override
  Future<bool> undoDelete(EventDeletion deletion) async {
    if (fail) throw StateError('injected');
    return super.undoDelete(deletion);
  }
}

Future<void> deleteThroughUi(WidgetTester tester, String title) async {
  await tester.ensureVisible(find.text(title));
  await tester.tap(find.text(title));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('事件操作'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('删除事件'));
  await tester.pumpAndSettle();
}

void main() {
  final event = Event(
    id: 'delete',
    title: '待删除事件',
    date: DateTime.now(),
    notes: '保留备注',
  );
  testWidgets('撤销提示显示约六秒后自动消失，删除保持生效', (tester) async {
    final store = MemoryEventStore([event]);
    await tester.pumpWidget(DailyApp(store: store));
    await tester.pumpAndSettle();
    await deleteThroughUi(tester, event.title);
    expect(find.text('撤销'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('撤销'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('撤销'), findsNothing);
    expect(find.text('已删除：${event.title}'), findsNothing);
    expect(await store.loadEvents(), isEmpty);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('删除后搜索不可见，底部撤销恢复同一事件，无回收站入口', (tester) async {
    final store = MemoryEventStore([event]);
    await tester.pumpWidget(DailyApp(store: store));
    await tester.pumpAndSettle();
    await deleteThroughUi(tester, event.title);
    expect(await store.loadEvents(), isEmpty);
    expect(find.text(event.title), findsNothing);
    await tester.tap(find.byTooltip('搜索事件'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '待删除');
    await tester.pumpAndSettle();
    expect(find.text('没有找到相关事件'), findsOneWidget);
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('撤销'));
    await tester.pumpAndSettle();
    expect((await store.loadEvents()).single.id, event.id);
    expect(find.text(event.title), findsOneWidget);
    await tester.tap(find.byTooltip('更多'));
    await tester.pumpAndSettle();
    expect(find.text('回收站'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('删除失败留在详情且保留记录', (tester) async {
    final store = DeleteFailureStore([event]);
    await tester.pumpWidget(DailyApp(store: store));
    await tester.pumpAndSettle();
    await deleteThroughUi(tester, event.title);
    expect(find.text('删除失败，记录未被移除，请重试'), findsOneWidget);
    expect(find.text('保留备注'), findsOneWidget);
    expect((await store.loadEvents()).single.id, event.id);
    expect(find.text('撤销'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('撤销失败可从提示重试，快照不丢失', (tester) async {
    final store = UndoFailureStore([event]);
    await tester.pumpWidget(DailyApp(store: store));
    await tester.pumpAndSettle();
    await deleteThroughUi(tester, event.title);
    await tester.tap(find.text('撤销'));
    await tester.pumpAndSettle();
    expect(find.text('撤销失败，可重试'), findsOneWidget);
    store.fail = false;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect((await store.loadEvents()).single.notes, event.notes);
    expect(find.text(event.title), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
