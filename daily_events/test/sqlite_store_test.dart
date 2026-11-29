import 'dart:io';

import 'package:daily_events/data/sqlite_event_store.dart';
import 'package:daily_events/domain/draft.dart';
import 'package:daily_events/domain/event.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  final factory = databaseFactoryFfi;
  late Directory directory;
  late String path;
  late SqliteEventStore store;
  final day = DateTime(2026, 11, 11);
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('daily-events-sql-test-');
    path = p.join(directory.path, 'events.db');
    store = await SqliteEventStore.open(path: path, factory: factory);
  });
  tearDown(() async {
    await store.close();
    final target = p.normalize(directory.absolute.path);
    final tempRoot = p.normalize(Directory.systemTemp.absolute.path);
    if (!p.isWithin(tempRoot, target) ||
        !p.basename(target).startsWith('daily-events-sql-test-')) {
      throw StateError('Unsafe test cleanup path');
    }
    await directory.delete(recursive: true);
  });

  test('定时和未定时事件混排，重开后保留起止和顺序', () async {
    final start = day.add(const Duration(hours: 12)),
        end = start.add(const Duration(hours: 2));
    final events = [
      Event(
        id: 'early',
        title: '早',
        date: day,
        start: day.add(const Duration(hours: 8)),
      ),
      Event(id: 'later', title: '晚', date: day, start: start, end: end),
      Event(id: 'untimed', title: '待定', date: day),
    ];
    for (final event in events) {
      await store.saveEvent(event, draftKey: 'new');
    }
    expect((await store.loadEvents()).map((e) => e.id), [
      'untimed',
      'early',
      'later',
    ]);
    final ids = ['later', 'untimed', 'early'];
    await store.reorderDay(day, ids);
    await store.close();
    store = await SqliteEventStore.open(path: path, factory: factory);
    final loaded = await store.loadEvents();
    expect(loaded.map((e) => e.id), ids);
    expect(loaded.first.start, start);
    expect(loaded.first.end, end);
  });

  test('真实文件关闭重开后，所有时间形态、备注、取消与顺序完整保留', () async {
    final events = [
      Event(
        id: 'undated',
        title: '尚未安排',
        notes: "中文\n链接 https://example.com/?q='test'",
      ),
      Event(id: 'date', title: '当天事项', date: day, sortOrder: 42),
      Event(
        id: 'start',
        title: '结束未定',
        date: day,
        start: DateTime(2026, 11, 11, 9),
      ),
      Event(
        id: 'night',
        title: '跨天',
        date: day,
        start: DateTime(2026, 11, 11, 23),
        end: DateTime(2026, 11, 12, 1),
        location: '线上',
      ),
      Event(id: 'cancelled', title: '已取消', date: day, cancelled: true),
    ];
    for (final event in events) {
      await store.saveEvent(event, draftKey: EventDraft.keyFor(event.id));
    }
    await store.close();
    store = await SqliteEventStore.open(path: path, factory: factory);
    final loaded = {
      for (final event in await store.loadEvents()) event.id: event,
    };
    expect(loaded.length, events.length);
    for (final event in events) {
      final result = loaded[event.id]!;
      expect(
        [
          result.title,
          result.date,
          result.start,
          result.end,
          result.location,
          result.notes,
          result.cancelled,
          result.sortOrder,
        ],
        [
          event.title,
          event.date,
          event.start,
          event.end,
          event.location,
          event.notes,
          event.cancelled,
          event.sortOrder,
        ],
      );
    }
  });
  test('编辑更新同一行，保留创建时间', () async {
    await store.saveEvent(
      Event(id: 'one', title: '旧标题'),
      draftKey: 'new',
    );
    final raw = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    final created = (await raw.query('events')).single['created_at'];
    await store.saveEvent(
      Event(id: 'one', title: '新标题', notes: '新备注'),
      draftKey: 'event:one',
    );
    final rows = await raw.query('events');
    expect(rows.length, 1);
    expect(rows.single['created_at'], created);
    expect(rows.single['notes'], '新备注');
    await raw.close();
  });
  test('空标题草稿独立保存，重开不成为正式事件，提交后事务清除', () async {
    const draft = EventDraft(title: '', notes: '尚未提交');
    await store.saveDraft(draft);
    await store.close();
    store = await SqliteEventStore.open(path: path, factory: factory);
    expect(await store.loadEvents(), isEmpty);
    expect((await store.loadDraft('new'))!.notes, '尚未提交');
    await store.saveEvent(
      Event(id: 'commit', title: '正式事件', notes: draft.notes),
      draftKey: 'new',
    );
    expect(await store.loadDraft('new'), isNull);
    expect((await store.loadEvents()).single.notes, draft.notes);
  });
  test('清除草稿失败时，正式事件写入也回滚，草稿仍在', () async {
    await store.saveEvent(
      Event(id: 'atomic', title: '原记录', notes: '原备注'),
      draftKey: 'new',
    );
    const draft = EventDraft(eventId: 'atomic', title: '修改', notes: '新备注');
    await store.saveDraft(draft);
    final raw = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    await raw.execute(
      "CREATE TRIGGER fail_draft_delete BEFORE DELETE ON drafts BEGIN SELECT RAISE(ABORT, 'injected test failure'); END",
    );
    await expectLater(
      store.saveEvent(draft.toEvent('atomic'), draftKey: draft.key),
      throwsA(anything),
    );
    expect((await store.loadEvents()).single.notes, '原备注');
    expect((await store.loadDraft(draft.key))!.notes, '新备注');
    await raw.execute('DROP TRIGGER fail_draft_delete');
    await raw.close();
  });
  test('v1 升级 v2 保留旧事件并添加草稿表', () async {
    final legacyPath = p.join(directory.path, 'legacy.db');
    final legacy = await factory.openDatabase(
      legacyPath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, version) => migrateDatabase(db, 0, 1),
      ),
    );
    await legacy.insert('events', {
      'id': 'legacy',
      'title': '旧版记录',
      'location': '',
      'notes': '旧备注',
      'cancelled': 1,
      'sort_order': 7,
      'created_at': '2026-11-01',
      'updated_at': '2026-11-01',
    });
    await legacy.close();
    final upgraded = await SqliteEventStore.open(
      path: legacyPath,
      factory: factory,
    );
    expect((await upgraded.loadEvents()).single.notes, '旧备注');
    expect((await upgraded.loadEvents()).single.sortOrder, 7);
    await upgraded.saveDraft(const EventDraft(title: '迁移后草稿'));
    expect((await upgraded.loadDraft('new'))!.title, '迁移后草稿');
    await upgraded.close();
  });
  test('拒绝较新版本数据库，原记录不被删除', () async {
    await store.saveEvent(
      Event(id: 'future', title: '保留'),
      draftKey: 'new',
    );
    await store.close();
    final newer = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 3,
        onUpgrade: (db, oldVersion, newVersion) async {},
      ),
    );
    await newer.close();
    await expectLater(
      SqliteEventStore.open(path: path, factory: factory),
      throwsA(anything),
    );
    final preserved = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(version: 3),
    );
    expect((await preserved.query('events')).single['title'], '保留');
    await preserved.close();
  });
  test('删除及撤销完整保留事件、创建时间和编辑草稿，互不覆盖', () async {
    final original = Event(
      id: 'delete',
      title: '删除测试',
      date: day,
      start: DateTime(2026, 11, 11, 23),
      end: DateTime(2026, 11, 12, 1),
      notes: '原备注\n链接',
      location: '线上',
      cancelled: true,
      sortOrder: 42,
    );
    await store.saveEvent(original, draftKey: 'new');
    await store.saveDraft(
      const EventDraft(eventId: 'delete', title: '编辑草稿', notes: '未提交'),
    );
    await store.saveDraft(const EventDraft(title: '无关的新建草稿'));
    final raw = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    final before = (await raw.query('events')).single;
    final deletion = await store.deleteEvent(original.id);
    expect(await store.loadEvents(), isEmpty);
    expect(await raw.query('events'), isEmpty, reason: '没有持久化回收站或隐藏事件行');
    expect(await store.loadDraft('event:delete'), isNull);
    expect((await store.loadDraft('new'))!.title, '无关的新建草稿');
    await store.close();
    store = await SqliteEventStore.open(path: path, factory: factory);
    expect(await store.loadEvents(), isEmpty);
    expect(await store.undoDelete(deletion), isTrue);
    expect((await raw.query('events')).single, before);
    expect((await store.loadDraft('event:delete'))!.notes, '未提交');
    await store.saveEvent(
      Event(id: 'delete', title: '后来的新内容'),
      draftKey: 'event:delete',
    );
    expect(await store.undoDelete(deletion), isFalse);
    expect((await store.loadEvents()).single.title, '后来的新内容');
    await raw.close();
  });
  test('删除过程失败会回滚事件与草稿', () async {
    await store.saveEvent(
      Event(id: 'rollback-delete', title: '保留'),
      draftKey: 'new',
    );
    await store.saveDraft(
      const EventDraft(eventId: 'rollback-delete', title: '保留草稿'),
    );
    final raw = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    await raw.execute(
      "CREATE TRIGGER fail_delete BEFORE DELETE ON drafts BEGIN SELECT RAISE(ABORT, 'injected'); END",
    );
    await expectLater(store.deleteEvent('rollback-delete'), throwsA(anything));
    expect((await store.loadEvents()).single.title, '保留');
    expect((await store.loadDraft('event:rollback-delete'))!.title, '保留草稿');
    await raw.execute('DROP TRIGGER fail_delete');
    await raw.close();
  });
  test('撤销过程失败不产生半份数据，保留快照可重试', () async {
    await store.saveEvent(
      Event(id: 'retry-undo', title: '可恢复'),
      draftKey: 'new',
    );
    await store.saveDraft(
      const EventDraft(eventId: 'retry-undo', title: '原草稿'),
    );
    final deletion = await store.deleteEvent('retry-undo');
    final raw = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    await raw.execute(
      "CREATE TRIGGER fail_undo BEFORE INSERT ON drafts BEGIN SELECT RAISE(ABORT, 'injected'); END",
    );
    await expectLater(store.undoDelete(deletion), throwsA(anything));
    expect(await store.loadEvents(), isEmpty);
    await raw.execute('DROP TRIGGER fail_undo');
    expect(await store.undoDelete(deletion), isTrue);
    expect((await store.loadDraft('event:retry-undo'))!.title, '原草稿');
    await raw.close();
  });
  test('损坏文件打开失败，不删除或重建原文件', () async {
    final badPath = p.join(directory.path, 'corrupt.db');
    final bytes = List<int>.generate(128, (index) => index);
    await File(badPath).writeAsBytes(bytes);
    await expectLater(
      SqliteEventStore.open(path: badPath, factory: factory),
      throwsA(anything),
    );
    expect(await File(badPath).readAsBytes(), bytes);
  });
}
