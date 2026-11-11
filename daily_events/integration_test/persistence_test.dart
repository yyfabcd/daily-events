// Two separate runs prove persistence across an APK replacement and process exit.
// Uses its own database; never deletes or modifies daily_events.db.
// Always pass --no-uninstall for BOTH phases so the test sandbox survives.
import 'package:daily_events/data/sqlite_event_store.dart';
import 'package:daily_events/domain/draft.dart';
import 'package:daily_events/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const phase = String.fromEnvironment('PERSISTENCE_PHASE');
  testWidgets('native SQLite persistence: $phase', (tester) async {
    expect(['write', 'verify'], contains(phase));
    final root = await getDatabasesPath();
    expect(root, contains('dev.local.daily_events.storage_test'));
    final path = p.join(root, 'daily_events_persistence_smoke.db');
    Future<void> cleanTestFile() async {
      if (!p.equals(p.dirname(path), root) ||
          p.basename(path) != 'daily_events_persistence_smoke.db') {
        throw StateError('Unsafe test database path');
      }
      await deleteDatabase(path);
    }

    if (phase == 'write') {
      await cleanTestFile();
    } else {
      expect(
        await databaseExists(path),
        isTrue,
        reason: 'The previous process must have left a real database file',
      );
    }
    var store = await SqliteEventStore.open(path: path);
    try {
      if (phase == 'verify') {
        final event = (await store.loadEvents()).single;
        expect(event.title, 'SQLite真机验证');
        expect(event.date, isNull);
        expect(event.notes, '已提交的中文备注\nhttps://example.com');
        expect(
          (await store.loadDraft(EventDraft.keyFor(event.id)))!.notes,
          '未提交的备注草稿',
        );
      }
      await tester.pumpWidget(DailyApp(store: store));
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      if (phase == 'write') {
        await tester.tap(find.byTooltip('新增事件'));
        await tester.pumpAndSettle(const Duration(milliseconds: 500));
        await tester.enterText(
          find.byKey(const ValueKey('event-title')),
          'SQLite真机验证',
        );
        await tester.tap(find.byTooltip('清除日期'));
        await tester.pumpAndSettle(const Duration(milliseconds: 500));
        await tester.drag(find.byType(ListView), const Offset(0, -350));
        await tester.pumpAndSettle(const Duration(milliseconds: 500));
        await tester.enterText(
          find.byKey(const ValueKey('event-notes')),
          '已提交的中文备注\nhttps://example.com',
        );
        await tester.tap(find.text('保存'));
        await tester.pumpAndSettle(const Duration(milliseconds: 500));
        expect((await store.loadEvents()).single.title, 'SQLite真机验证');
        expect(await store.loadDraft('new'), isNull);
      }
      if (phase == 'verify') {
        await tester.tap(find.text('尚未安排  1'));
        await tester.pumpAndSettle(const Duration(milliseconds: 500));
      }
      await tester.ensureVisible(find.text('SQLite真机验证'));
      await tester.tap(find.text('SQLite真机验证'));
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      await tester.ensureVisible(find.text('编辑备注'));
      await tester.tap(find.text('编辑备注'));
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      if (phase == 'write') {
        await tester.enterText(
          find.byKey(const ValueKey('event-notes')),
          '未提交的备注草稿',
        );
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle(const Duration(milliseconds: 500));
        final event = (await store.loadEvents()).single;
        expect(event.notes, '已提交的中文备注\nhttps://example.com');
        expect(
          (await store.loadDraft(EventDraft.keyFor(event.id)))!.notes,
          '未提交的备注草稿',
        );
      } else {
        // Note focus scrolls the restore banner above the viewport on a phone.
        // Verify the restored field value rather than an off-screen banner.
        expect(
          tester
              .widget<TextFormField>(find.byKey(const ValueKey('event-notes')))
              .controller!
              .text,
          '未提交的备注草稿',
        );
        await tester.tap(find.text('保存'));
        await tester.pumpAndSettle(const Duration(milliseconds: 500));
        expect(find.text('未提交的备注草稿'), findsOneWidget);
        final event = (await store.loadEvents()).single;
        expect(event.notes, '未提交的备注草稿');
        expect(await store.loadDraft(EventDraft.keyFor(event.id)), isNull);
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      await store.close();
      store = await SqliteEventStore.open(path: path);
      expect((await store.loadEvents()).single.title, 'SQLite真机验证');
    } finally {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      await store.close();
    }
    if (phase == 'verify') await cleanTestFile();
  });
}
