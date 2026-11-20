import 'dart:convert';
import 'dart:io';

import 'package:daily_events/data/backup.dart';
import 'package:daily_events/data/sqlite_event_store.dart';
import 'package:daily_events/domain/draft.dart';
import 'package:daily_events/domain/event.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  test('备份往返、拒绝损坏、事务回滚和重复合并', () async {
    final folder = await Directory.systemTemp.createTemp('daily-backup-');
    final source = await SqliteEventStore.open(
      path: '${folder.path}/source.db',
      factory: databaseFactoryFfi,
    );
    final targetPath = '${folder.path}/target.db';
    final target = await SqliteEventStore.open(
      path: targetPath,
      factory: databaseFactoryFfi,
    );
    final control = await databaseFactoryFfi.openDatabase(targetPath);
    try {
      await source.saveEvent(
        Event(
          id: 'a',
          title: '跨天',
          notes: '第一行\n网址 https://example.org',
          sortOrder: 7,
          date: DateTime(2026, 11, 20),
          start: DateTime(2026, 11, 20, 23),
          end: DateTime(2026, 11, 21, 1),
        ),
        draftKey: 'new',
      );
      await source.saveDraft(const EventDraft(title: '', notes: '未命名草稿'));
      await source.saveDraft(const EventDraft(eventId: 'a', title: '编辑中'));
      final original = await source.exportBackup();
      final backup = EventBackup.parse(original);
      await control.execute(
        "CREATE TRIGGER reject_import BEFORE INSERT ON drafts BEGIN SELECT RAISE(ABORT,'test'); END",
      );
      await expectLater(
        target.restoreBackup(backup),
        throwsA(isA<DatabaseException>()),
      );
      expect(await target.loadEvents(), isEmpty);
      await control.execute('DROP TRIGGER reject_import');
      expect(await target.restoreBackup(backup), (1, 2));
      expect(jsonDecode(await target.exportBackup()), jsonDecode(original));
      await target.saveEvent(
        Event(id: 'a', title: '本机较新'),
        draftKey: 'event:a',
      );
      await target.saveDraft(const EventDraft(title: '本机草稿'));
      expect(await target.restoreBackup(backup), (0, 1));
      expect((await target.loadEvents()).single.title, '本机较新');
      expect((await target.loadDraft('new'))!.title, '本机草稿');
      expect(await target.restoreBackup(backup), (0, 0));
      final before = await target.exportBackup();
      final damaged = jsonDecode(original);
      damaged['drafts'][0]['updated_at'] = false;
      expect(
        () => EventBackup.parse(jsonEncode(damaged)),
        throwsFormatException,
      );
      expect(
        () => EventBackup.parse(original.substring(0, 16)),
        throwsFormatException,
      );
      expect(await target.exportBackup(), before);
    } finally {
      await control.close();
      await source.close();
      await target.close();
      await folder.delete(recursive: true);
    }
  });
}
