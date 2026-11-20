import 'dart:convert';

import '../domain/draft.dart';
import '../domain/event.dart';

typedef BackupRow = Map<String, Object?>;

abstract interface class BackupStore {
  Future<String> exportBackup();
  Future<(int, int)> restoreBackup(EventBackup backup);
}

class EventBackup {
  EventBackup._(this.events, this.drafts);

  final List<BackupRow> events;
  final List<BackupRow> drafts;

  static String encode(List<BackupRow> events, List<BackupRow> drafts) =>
      jsonEncode({
        'format': 'daily-events',
        'version': 1,
        'events': events,
        'drafts': drafts,
      });

  static EventBackup parse(String source) {
    final json = jsonDecode(source);
    if (json is! Map ||
        json['format'] != 'daily-events' ||
        json['version'] != 1) {
      throw const FormatException('无法识别备份版本');
    }
    List<BackupRow> rows(String name, {required bool draft}) {
      final list = json[name];
      if (list is! List) throw const FormatException('缺少记录列表');
      final ids = <String>{};
      return List.unmodifiable(
        list.map((item) {
          const common = {
            'title',
            'event_date',
            'start_time',
            'end_time',
            'location',
            'notes',
            'cancelled',
            'sort_order',
            'updated_at',
          };
          final columns = {
            ...common,
            if (draft) ...[
              'draft_key',
              'event_id',
            ] else ...[
              'id',
              'created_at',
              'deleted_at',
            ],
          };
          if (item is! Map<String, dynamic> ||
              item.length != columns.length ||
              !columns.every(item.containsKey)) {
            throw const FormatException('备份字段不完整');
          }
          String string(String key) {
            final value = item[key];
            if (value is! String) throw FormatException('字段格式错误：$key');
            return value;
          }

          DateTime? date(String key) {
            if (item[key] == null) return null;
            final value = string(key);
            final parsed = DateTime.tryParse(value);
            if (parsed == null ||
                (key == 'event_date'
                    ? parsed.toIso8601String().split('T').first != value
                    : parsed.toIso8601String() != value)) {
              throw FormatException('日期格式错误：$key');
            }
            return parsed;
          }

          final id = string(draft ? 'draft_key' : 'id');
          if (id.isEmpty ||
              !ids.add(id) ||
              DateTime.tryParse(string('updated_at')) == null ||
              item['sort_order'] is! int ||
              item['cancelled'] is! int ||
              ![0, 1].contains(item['cancelled'])) {
            throw const FormatException('备份记录无效');
          }
          string('location');
          string('notes');
          final title = string('title');
          final day = date('event_date'),
              start = date('start_time'),
              end = date('end_time');
          if (draft) {
            final eventId = item['event_id'];
            if ((eventId != null && eventId is! String) ||
                EventDraft.keyFor(eventId as String?) != id) {
              throw const FormatException('草稿标识无效');
            }
          } else {
            if (DateTime.tryParse(string('created_at')) == null ||
                item['deleted_at'] != null) {
              throw const FormatException('事件状态无效');
            }
            Event(id: id, title: title, date: day, start: start, end: end);
          }
          return Map<String, Object?>.unmodifiable(item);
        }),
      );
    }

    final events = rows('events', draft: false);
    final drafts = rows('drafts', draft: true);
    final eventIds = events.map((row) => row['id']).toSet();
    if (drafts.any(
      (row) => row['event_id'] != null && !eventIds.contains(row['event_id']),
    )) {
      throw const FormatException('草稿关联的事件缺失');
    }
    return EventBackup._(events, drafts);
  }
}
