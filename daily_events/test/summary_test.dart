import 'package:daily_events/domain/event.dart';
import 'package:daily_events/domain/summary.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final day = DateTime(2026, 11, 11);
  Event event(String id, int start, int end, {bool cancelled = false}) => Event(
    id: id,
    title: id,
    date: day,
    start: DateTime(2026, 11, 11, start),
    end: DateTime(2026, 11, 11, end),
    cancelled: cancelled,
  );
  test('占用合并重叠区间，排除取消，未定时间不猜时长', () {
    final result = summarizeDay([
      event('a', 9, 11),
      event('b', 10, 12),
      event('c', 13, 15, cancelled: true),
      Event(id: 'd', title: '未定', date: day),
      Event(
        id: 'e',
        title: '结束未定',
        date: day,
        start: DateTime(2026, 11, 11, 18),
      ),
      Event(id: 'f', title: '无日期'),
    ], day);
    expect(result.occupied, const Duration(hours: 3));
    expect(result.untimed, 1);
    expect(result.openEnded, 1);
  });
  test('跨天占用在午夜切开，结束午夜不计入下一天', () {
    final events = [event('night', 23, 25)];
    expect(summarizeDay(events, day).occupied, const Duration(hours: 1));
    expect(
      summarizeDay(events, DateTime(2026, 11, 12)).occupied,
      const Duration(hours: 1),
    );
    expect(
      summarizeDay([
        event('midnight', 23, 24),
      ], DateTime(2026, 11, 12)).occupied,
      Duration.zero,
    );
  });
}
