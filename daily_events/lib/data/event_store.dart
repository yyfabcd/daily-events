import '../domain/event.dart';
import '../domain/draft.dart';

abstract interface class EventStore {
  Future<List<Event>> loadEvents();
  Future<void> saveEvent(Event event, {required String draftKey});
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
  Future<void> saveEvent(Event event, {required String draftKey}) async {
    _events[event.id] = event;
    _drafts.remove(draftKey);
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
