import 'package:daily_events/data/sqlite_event_store.dart';
import 'package:daily_events/domain/event.dart';
import 'package:daily_events/domain/draft.dart';
import 'package:daily_events/ui/backup_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sqflite/sqflite.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('系统文件选择器导出并恢复到独立 SQLite 库', (tester) async {
    final root = await getDatabasesPath();
    expect(root, contains('dev.local.daily_events.storage_test'));
    final id = DateTime.now().microsecondsSinceEpoch;
    final paths = ['$root/backup-source-$id.db', '$root/backup-target-$id.db'];
    final source = await SqliteEventStore.open(path: paths.first);
    final target = await SqliteEventStore.open(path: paths.last);
    Future<void> waitFor(String text) async {
      final deadline = DateTime.now().add(const Duration(minutes: 3));
      while (find.text(text).evaluate().isEmpty &&
          DateTime.now().isBefore(deadline)) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(find.text(text), findsOneWidget);
    }

    try {
      await source.saveEvent(
        Event(id: 'sample', title: '备份验证', notes: '中文备注'),
        draftKey: 'new',
      );
      await source.saveDraft(const EventDraft(title: '未保存'));
      await tester.pumpWidget(MaterialApp(home: BackupPage(store: source)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('导出备份'));
      await waitFor('备份已导出');
      await tester.pumpWidget(MaterialApp(home: BackupPage(store: target)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('导入备份'));
      await waitFor('确认导入');
      await tester.tap(find.text('确认导入'));
      await waitFor('已导入 1 个事件、1 份草稿，跳过 0 条重复记录');
      expect(await target.exportBackup(), await source.exportBackup());
    } finally {
      await source.close();
      await target.close();
      for (final path in paths) {
        await deleteDatabase(path);
      }
    }
  }, timeout: const Timeout(Duration(minutes: 8)));
}
