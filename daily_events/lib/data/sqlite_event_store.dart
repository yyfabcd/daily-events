import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../domain/event.dart';
import '../domain/draft.dart';
import 'event_store.dart';
import 'backup.dart';

const databaseVersion = 2;

Future<void> migrateDatabase(
  Database db,
  int oldVersion,
  int newVersion,
) async {
  if (oldVersion < 1 && newVersion >= 1) {
    await db.execute('''CREATE TABLE events (
      id TEXT PRIMARY KEY NOT NULL,
      title TEXT NOT NULL CHECK(length(trim(title)) > 0),
      event_date TEXT, start_time TEXT, end_time TEXT,
      location TEXT NOT NULL, notes TEXT NOT NULL,
      cancelled INTEGER NOT NULL CHECK(cancelled IN (0,1)),
      sort_order INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL, updated_at TEXT NOT NULL, deleted_at TEXT,
      CHECK(event_date IS NOT NULL OR (start_time IS NULL AND end_time IS NULL)),
      CHECK(start_time IS NULL OR substr(start_time,1,10) = event_date),
      CHECK(end_time IS NULL OR (start_time IS NOT NULL AND end_time > start_time))
    )''');
    await db.execute(
      'CREATE INDEX events_timeline ON events(event_date,start_time,sort_order,id)',
    );
  }
  if (oldVersion < 2 && newVersion >= 2) {
    await db.execute('''CREATE TABLE drafts (
      draft_key TEXT PRIMARY KEY NOT NULL, event_id TEXT,
      title TEXT NOT NULL, event_date TEXT, start_time TEXT, end_time TEXT,
      location TEXT NOT NULL, notes TEXT NOT NULL,
      cancelled INTEGER NOT NULL, sort_order INTEGER NOT NULL,
      updated_at TEXT NOT NULL
    )''');
  }
}

class SqliteEventStore implements EventStore, BackupStore {
  SqliteEventStore._(this._db);
  final Database _db;

  @override
  Future<void> reorderDay(DateTime day, List<String> ids) =>
      _db.transaction((txn) async {
        final rows = await txn.query(
          'events',
          columns: ['id'],
          where: 'event_date = ? AND deleted_at IS NULL',
          whereArgs: [day.toIso8601String().split('T').first],
        );
        final current = rows.map((r) => r['id']).toSet();
        if (current.length != ids.length ||
            !current.containsAll(ids) ||
            ids.toSet().length != ids.length) {
          throw StateError('事件已变化');
        }
        final now = DateTime.now().toUtc().toIso8601String();
        final batch = txn.batch();
        for (var i = 0; i < ids.length; i++) {
          batch.update(
            'events',
            {'sort_order': Event.manualRank(i, ids.length), 'updated_at': now},
            where: 'id = ?',
            whereArgs: [ids[i]],
          );
          batch.update(
            'drafts',
            {'sort_order': Event.manualRank(i, ids.length)},
            where: 'event_id = ?',
            whereArgs: [ids[i]],
          );
        }
        await batch.commit(noResult: true);
      });

  @override
  Future<String> exportBackup() => _db.transaction(
    (txn) async => EventBackup.encode(
      await txn.query('events', where: 'deleted_at IS NULL'),
      await txn.query('drafts'),
    ),
  );

  @override
  Future<(int, int)> restoreBackup(EventBackup backup) =>
      _db.transaction((txn) async {
        Future<int> insertMissing(
          String table,
          String key,
          List<BackupRow> rows,
        ) async {
          final keys = (await txn.query(
            table,
            columns: [key],
          )).map((row) => row[key]).toSet();
          var count = 0;
          for (final row in rows) {
            if (keys.add(row[key])) {
              await txn.insert(table, row);
              count++;
            }
          }
          return count;
        }

        return (
          await insertMissing('events', 'id', backup.events),
          await insertMissing('drafts', 'draft_key', backup.drafts),
        );
      });

  static Future<SqliteEventStore> openDefault() async =>
      open(path: p.join(await getDatabasesPath(), 'daily_events.db'));

  static Future<SqliteEventStore> open({
    required String path,
    DatabaseFactory? factory,
  }) async {
    final db = await (factory ?? databaseFactory).openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: databaseVersion,
        singleInstance: false,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, version) => migrateDatabase(db, 0, version),
        onUpgrade: migrateDatabase,
        onDowngrade: (db, oldVersion, newVersion) async =>
            throw StateError('数据库版本较新，请使用较新的应用版本'),
      ),
    );
    return SqliteEventStore._(db);
  }

  @override
  Future<List<Event>> loadEvents() async => (await _db.query(
    'events',
    where: 'deleted_at IS NULL',
    orderBy: 'event_date ASC,MIN(sort_order,0) ASC,start_time ASC,sort_order ASC,id ASC',
  )).map(_eventFromRow).toList();

  @override
  Future<void> saveEvent(Event event, {required String draftKey}) =>
      _db.transaction((txn) async {
        final existing = await txn.query(
          'events',
          columns: ['created_at'],
          where: 'id = ?',
          whereArgs: [event.id],
        );
        final now = DateTime.now().toUtc().toIso8601String();
        final values = <String, Object?>{
          'id': event.id,
          ..._content(
            event.title.trim(),
            event.date,
            event.start,
            event.end,
            event.location.trim(),
            event.notes,
            event.cancelled,
            event.sortOrder,
          ),
          'created_at': existing.isEmpty ? now : existing.single['created_at'],
          'updated_at': now,
        };
        if (existing.isEmpty) {
          await txn.insert('events', values);
        } else {
          await txn.update(
            'events',
            values,
            where: 'id = ?',
            whereArgs: [event.id],
          );
        }
        await txn.delete(
          'drafts',
          where: 'draft_key = ?',
          whereArgs: [draftKey],
        );
      });

  @override
  Future<EventDeletion> deleteEvent(String id) => _db.transaction((txn) async {
    final rows = await txn.query(
      'events',
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
    );
    if (rows.isEmpty) throw StateError('Event not found');
    final drafts = await txn.query(
      'drafts',
      where: 'draft_key = ?',
      whereArgs: [EventDraft.keyFor(id)],
    );
    final row = rows.single;
    final deletion = EventDeletion(
      event: _eventFromRow(row),
      draft: drafts.isEmpty ? null : _draftFromRow(drafts.single),
      createdAt: row['created_at'] as String,
      updatedAt: row['updated_at'] as String,
    );
    await txn.delete('events', where: 'id = ?', whereArgs: [id]);
    await txn.delete(
      'drafts',
      where: 'draft_key = ?',
      whereArgs: [EventDraft.keyFor(id)],
    );
    return deletion;
  });

  @override
  Future<bool> undoDelete(EventDeletion deletion) =>
      _db.transaction((txn) async {
        final event = deletion.event;
        if ((await txn.query(
          'events',
          columns: ['id'],
          where: 'id = ?',
          whereArgs: [event.id],
        )).isNotEmpty) {
          return false;
        }
        final draft = deletion.draft;
        if (draft != null &&
            (await txn.query(
              'drafts',
              columns: ['draft_key'],
              where: 'draft_key = ?',
              whereArgs: [draft.key],
            )).isNotEmpty) {
          return false;
        }
        final now = DateTime.now().toUtc().toIso8601String();
        await txn.insert('events', {
          'id': event.id,
          ..._content(
            event.title,
            event.date,
            event.start,
            event.end,
            event.location,
            event.notes,
            event.cancelled,
            event.sortOrder,
          ),
          'created_at': deletion.createdAt ?? now,
          'updated_at': deletion.updatedAt ?? now,
        });
        if (draft != null) await txn.insert('drafts', _draftValues(draft));
        return true;
      });

  @override
  Future<EventDraft?> loadDraft(String key) async {
    final rows = await _db.query(
      'drafts',
      where: 'draft_key = ?',
      whereArgs: [key],
    );
    if (rows.isEmpty) return null;
    return _draftFromRow(rows.single);
  }

  @override
  Future<void> saveDraft(EventDraft draft) => _db.transaction((txn) async {
    await txn.insert(
      'drafts',
      _draftValues(draft),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  });
  @override
  Future<void> removeDraft(String key) async {
    await _db.delete('drafts', where: 'draft_key = ?', whereArgs: [key]);
  }

  @override
  Future<void> close() => _db.close();
}

EventDraft _draftFromRow(Map<String, Object?> row) => EventDraft(
  eventId: row['event_id'] as String?,
  title: row['title'] as String,
  date: _date(row['event_date']),
  start: _date(row['start_time']),
  end: _date(row['end_time']),
  location: row['location'] as String,
  notes: row['notes'] as String,
  cancelled: row['cancelled'] == 1,
  sortOrder: row['sort_order'] as int,
);

Map<String, Object?> _draftValues(EventDraft draft) => {
  'draft_key': draft.key,
  'event_id': draft.eventId,
  ..._content(
    draft.title,
    draft.date,
    draft.start,
    draft.end,
    draft.location,
    draft.notes,
    draft.cancelled,
    draft.sortOrder,
  ),
  'updated_at': DateTime.now().toUtc().toIso8601String(),
};

Map<String, Object?> _content(
  String title,
  DateTime? date,
  DateTime? start,
  DateTime? end,
  String location,
  String notes,
  bool cancelled,
  int order,
) => {
  'title': title,
  'event_date': date == null
      ? null
      : dayOf(date).toIso8601String().split('T').first,
  'start_time': start?.toIso8601String(),
  'end_time': end?.toIso8601String(),
  'location': location,
  'notes': notes,
  'cancelled': cancelled ? 1 : 0,
  'sort_order': order,
};
DateTime? _date(Object? value) =>
    value == null ? null : DateTime.parse(value as String);
Event _eventFromRow(Map<String, Object?> row) => Event(
  id: row['id'] as String,
  title: row['title'] as String,
  date: _date(row['event_date']),
  start: _date(row['start_time']),
  end: _date(row['end_time']),
  location: row['location'] as String,
  notes: row['notes'] as String,
  cancelled: row['cancelled'] == 1,
  sortOrder: row['sort_order'] as int,
);
