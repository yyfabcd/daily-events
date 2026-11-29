import '../domain/event.dart';

String dateLabel(DateTime date) =>
    '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}';
String weekdayLabel(DateTime date) => '周${'一二三四五六日'[date.weekday - 1]}';
String dayLabel(DateTime date, {bool weekday = true}) =>
    '${date.month} 月 ${date.day} 日${weekday ? ' · ${weekdayLabel(date)}' : ''}';
String timeLabel(DateTime date) =>
    '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
String eventTime(Event event) {
  if (event.start == null) return '未定时间';
  if (event.end == null) return '${timeLabel(event.start!)} · 结束时间未定';
  final otherDay = dayOf(event.start!) != dayOf(event.end!);
  return '${timeLabel(event.start!)} — ${otherDay ? '${dayLabel(event.end!, weekday: false)} ' : ''}${timeLabel(event.end!)}';
}

String relativeDay(DateTime date, DateTime now) {
  final today = dayOf(now);
  if (date == today) return '今天';
  if (date == DateTime(today.year, today.month, today.day + 1)) return '明天';
  if (date == DateTime(today.year, today.month, today.day - 1)) return '昨天';
  return '${date.month} 月 ${date.day} 日';
}
