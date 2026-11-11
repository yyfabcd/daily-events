import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../domain/event.dart';
import '../domain/draft.dart';
import 'event_store.dart';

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

class SqliteEventStore implements EventStore {
  SqliteEventStore._(this._db);
  final Database _db;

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
    orderBy: 'event_date ASC,start_time ASC,sort_order ASC,id ASC',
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
  Future<EventDraft?> loadDraft(String key) async {
    final rows = await _db.query(
      'drafts',
      where: 'draft_key = ?',
      whereArgs: [key],
    );
    if (rows.isEmpty) return null;
    final row = rows.single;
    return EventDraft(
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
  }

  @override
  Future<void> saveDraft(EventDraft draft) => _db.transaction((txn) async {
    await txn.insert('drafts', {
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
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  });
  @override
  Future<void> removeDraft(String key) async {
    await _db.delete('drafts', where: 'draft_key = ?', whereArgs: [key]);
  }

  @override
  Future<void> close() => _db.close();
}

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
