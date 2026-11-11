// Run with --dart-define=PERSISTENCE_PHASE=delete --no-uninstall.
import 'package:daily_events/data/sqlite_event_store.dart';
import 'package:daily_events/domain/draft.dart';
import 'package:daily_events/domain/event.dart';
import 'package:daily_events/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('native delete and undo with SQLite', (tester) async {
    final root = await getDatabasesPath();
    expect(
      root,
      contains('dev.local.daily_events.storage_test'),
      reason: 'Never test against the production app sandbox',
    );
    final path = p.join(root, 'daily_events_delete_smoke.db');
    var store = await SqliteEventStore.open(path: path);
    try {
      final event = Event(
        id: 'deletion-fixture',
        title: '删除撤销验证',
        date: dayOf(DateTime.now()),
        notes: '原备注',
        sortOrder: 8,
      );
      await store.saveEvent(event, draftKey: 'new');
      await store.saveDraft(
        const EventDraft(
          eventId: 'deletion-fixture',
          title: '删除撤销验证',
          notes: '编辑草稿',
        ),
      );
      await tester.pumpWidget(DailyApp(store: store));
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      await tester.ensureVisible(find.text(event.title));
      await tester.tap(find.text(event.title));
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      await tester.tap(find.byTooltip('事件操作'));
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      await tester.tap(find.text('删除事件'));
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      expect(await store.loadEvents(), isEmpty);
      expect(await store.loadDraft('event:deletion-fixture'), isNull);
      await tester.tap(find.text('撤销'));
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      expect((await store.loadEvents()).single.notes, event.notes);
      expect((await store.loadDraft('event:deletion-fixture'))!.notes, '编辑草稿');
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      await store.close();
      store = await SqliteEventStore.open(path: path);
      expect((await store.loadEvents()).single.sortOrder, 8);
      await store.deleteEvent(event.id);
      await store.close();
      store = await SqliteEventStore.open(path: path);
      expect(await store.loadEvents(), isEmpty);
    } finally {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      await store.close();
      if (!p.equals(p.dirname(path), root) ||
          p.basename(path) != 'daily_events_delete_smoke.db') {
        throw StateError('Unsafe test database path');
      }
      await deleteDatabase(path);
    }
  });
}
