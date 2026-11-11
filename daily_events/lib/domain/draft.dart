import 'dart:convert';

import 'event.dart';

class EventDraft {
  const EventDraft({
    this.eventId,
    required this.title,
    this.date,
    this.start,
    this.end,
    this.location = '',
    this.notes = '',
    this.cancelled = false,
    this.sortOrder = 0,
  });
  final String? eventId;
  final String title;
  final DateTime? date;
  final DateTime? start;
  final DateTime? end;
  final String location;
  final String notes;
  final bool cancelled;
  final int sortOrder;
  String get key => keyFor(eventId);
  static String keyFor(String? id) => id == null ? 'new' : 'event:$id';
  String get signature => jsonEncode([
    eventId,
    title,
    date?.toIso8601String(),
    start?.toIso8601String(),
    end?.toIso8601String(),
    location,
    notes,
    cancelled,
    sortOrder,
  ]);
  Event toEvent(String id) => Event(
    id: id,
    title: title.trim(),
    date: date,
    start: start,
    end: end,
    location: location.trim(),
    notes: notes,
    cancelled: cancelled,
    sortOrder: sortOrder,
  );
}
