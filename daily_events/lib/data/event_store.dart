import '../domain/event.dart';
import '../domain/draft.dart';

// A short-lived undo snapshot. It is discarded with the deletion snackbar;
// it is never persisted as a recycle bin or a second event collection.
class EventDeletion {
  const EventDeletion({
    required this.event,
    this.draft,
    this.createdAt,
    this.updatedAt,
  });
  final Event event;
  final EventDraft? draft;
  final String? createdAt;
  final String? updatedAt;
}

abstract interface class EventStore {
  Future<List<Event>> loadEvents();
  Future<void> reorderDay(DateTime day, List<String> ids);
  Future<void> saveEvent(Event event, {required String draftKey});
  Future<EventDeletion> deleteEvent(String id);
  Future<bool> undoDelete(EventDeletion deletion);
  Future<EventDraft?> loadDraft(String key);
  Future<void> saveDraft(EventDraft draft);
  Future<void> removeDraft(String key);
  Future<void> close();
}

// Explicitly injected by tests and the visual renderer; production opens SQLite.
class MemoryEventStore implements EventStore {
  MemoryEventStore([Iterable<Event> events = const []])
    : _events = {for (final e in events) e.id: e};
  final Map<String, Event> _events;
  final Map<String, EventDraft> _drafts = {};
  @override
  Future<List<Event>> loadEvents() async => _events.values.toList();
  @override
  Future<void> reorderDay(DateTime day, List<String> ids) async {
    final current = _events.values
        .where((e) => e.date != null && dayOf(e.date!) == dayOf(day))
        .map((e) => e.id)
        .toSet();
    if (current.length != ids.length ||
        !current.containsAll(ids) ||
        ids.toSet().length != ids.length) {
      throw StateError('事件已变化');
    }
    for (var i = 0; i < ids.length; i++) {
      _events[ids[i]] = _events[ids[i]]!.withOrder(
        Event.manualRank(i, ids.length),
      );
    }
  }

  @override
  Future<void> saveEvent(Event event, {required String draftKey}) async {
    _events[event.id] = event;
    _drafts.remove(draftKey);
  }

  @override
  Future<EventDeletion> deleteEvent(String id) async {
    final event = _events.remove(id);
    if (event == null) throw StateError('Event not found');
    return EventDeletion(
      event: event,
      draft: _drafts.remove(EventDraft.keyFor(id)),
    );
  }

  @override
  Future<bool> undoDelete(EventDeletion deletion) async {
    if (_events.containsKey(deletion.event.id) ||
        (deletion.draft != null && _drafts.containsKey(deletion.draft!.key))) {
      return false;
    }
    _events[deletion.event.id] = deletion.event;
    if (deletion.draft != null) _drafts[deletion.draft!.key] = deletion.draft!;
    return true;
  }

  @override
  Future<EventDraft?> loadDraft(String key) async => _drafts[key];
  @override
  Future<void> saveDraft(EventDraft draft) async {
    _drafts[draft.key] = draft;
  }

  @override
  Future<void> removeDraft(String key) async {
    _drafts.remove(key);
  }

  @override
  Future<void> close() async {}
}
