import 'event.dart';

class DaySummary {
  const DaySummary(this.occupied, this.untimed, this.openEnded);
  final Duration occupied;
  final int untimed;
  final int openEnded;
}

DaySummary summarizeDay(Iterable<Event> events, DateTime date) {
  final from = dayOf(date);
  final until = DateTime(from.year, from.month, from.day + 1);
  final intervals = <(DateTime, DateTime)>[];
  var untimed = 0;
  var openEnded = 0;
  for (final event in events.where((e) => !e.cancelled && e.date != null)) {
    if (dayOf(event.date!) == from) {
      if (event.start == null) untimed++;
      if (event.start != null && event.end == null) openEnded++;
    }
    if (event.start == null ||
        event.end == null ||
        !event.end!.isAfter(from) ||
        !event.start!.isBefore(until)) {
      continue;
    }
    intervals.add((
      event.start!.isBefore(from) ? from : event.start!,
      event.end!.isAfter(until) ? until : event.end!,
    ));
  }
  intervals.sort((a, b) => a.$1.compareTo(b.$1));
  var occupied = Duration.zero;
  DateTime? start;
  DateTime? end;
  for (final interval in intervals) {
    if (start == null) {
      start = interval.$1;
      end = interval.$2;
    } else if (!interval.$1.isAfter(end!)) {
      if (interval.$2.isAfter(end)) end = interval.$2;
    } else {
      occupied += end.difference(start);
      start = interval.$1;
      end = interval.$2;
    }
  }
  if (start != null) occupied += end!.difference(start);
  return DaySummary(occupied, untimed, openEnded);
}
