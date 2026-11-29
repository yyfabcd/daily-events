enum EventStatus {
  unscheduled('尚未安排'),
  upcoming('未开始'),
  ongoing('进行中'),
  started('已开始'),
  today('当天事项'),
  ended('已结束'),
  cancelled('已取消');

  const EventStatus(this.label);
  final String label;
}

DateTime dayOf(DateTime value) => DateTime(value.year, value.month, value.day);

class Event {
  Event({
    required this.id,
    required this.title,
    this.date,
    this.start,
    this.end,
    this.location = '',
    this.notes = '',
    this.cancelled = false,
    this.sortOrder = 0,
  }) {
    if (title.trim().isEmpty) throw ArgumentError('标题不能为空');
    if (date == null && (start != null || end != null)) {
      throw ArgumentError('时间必须关联日期');
    }
    if (start != null && dayOf(start!) != dayOf(date!)) {
      throw ArgumentError('开始时间必须在事件日期内');
    }
    if (end != null && (start == null || !end!.isAfter(start!))) {
      throw ArgumentError('结束时间必须晚于开始时间');
    }
  }
  final String id;
  final String title;
  final DateTime? date;
  final DateTime? start;
  final DateTime? end;
  final String location;
  final String notes;
  final bool cancelled;
  final int sortOrder;

  // Negative ranks are explicit whole-day positions. Existing nonnegative
  // ranks retain their original role as chronological tie breakers.
  static int manualRank(int index, int count) => index - count;

  static int compareForDay(Event a, Event b) {
    if (a.sortOrder < 0 || b.sortOrder < 0) {
      final rank = a.sortOrder.compareTo(b.sortOrder);
      if (rank != 0) return rank;
    }
    final time = (a.start ?? dayOf(a.date!)).compareTo(
      b.start ?? dayOf(b.date!),
    );
    if (time != 0) return time;
    final rank = a.sortOrder.compareTo(b.sortOrder);
    return rank != 0 ? rank : a.id.compareTo(b.id);
  }

  Event withOrder(int order) => Event(
    id: id,
    title: title,
    date: date,
    start: start,
    end: end,
    location: location,
    notes: notes,
    cancelled: cancelled,
    sortOrder: order,
  );

  EventStatus statusAt(DateTime now) {
    if (cancelled) return EventStatus.cancelled;
    if (date == null) return EventStatus.unscheduled;
    if (start != null && end != null) {
      if (now.isBefore(start!)) return EventStatus.upcoming;
      return now.isBefore(end!) ? EventStatus.ongoing : EventStatus.ended;
    }
    if (dayOf(now).isAfter(dayOf(date!))) return EventStatus.ended;
    if (start != null) {
      return now.isBefore(start!) ? EventStatus.upcoming : EventStatus.started;
    }
    return dayOf(now) == dayOf(date!)
        ? EventStatus.today
        : EventStatus.upcoming;
  }

  // An event with no end occupies only its known start for conflict hints.
  bool overlaps(DateTime from, DateTime? until) {
    final otherStart = start;
    if (cancelled || otherStart == null) return false;
    if (otherStart == from) return true;
    if (otherStart.isBefore(from)) return end?.isAfter(from) ?? false;
    return until?.isAfter(otherStart) ?? false;
  }
}
