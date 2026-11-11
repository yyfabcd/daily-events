import 'package:daily_events/domain/event.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final day = DateTime(2026, 11, 11);
  Event event({
    DateTime? date,
    DateTime? start,
    DateTime? end,
    bool cancelled = false,
  }) => Event(
    id: 'one',
    title: '授课',
    date: date,
    start: start,
    end: end,
    cancelled: cancelled,
  );
  test('无日期不会自动结束；取消优先于时间状态', () {
    expect(event().statusAt(DateTime(2100)), EventStatus.unscheduled);
    expect(event(cancelled: true).statusAt(day), EventStatus.cancelled);
  });
  test('只有日期在午夜切换状态', () {
    final value = event(date: day);
    expect(
      value.statusAt(DateTime(2026, 11, 10, 23, 59)),
      EventStatus.upcoming,
    );
    expect(value.statusAt(day), EventStatus.today);
    expect(value.statusAt(DateTime(2026, 11, 12)), EventStatus.ended);
  });
  test('只有开始时间到点已开始，下一天结束', () {
    final value = event(date: day, start: DateTime(2026, 11, 11, 9));
    expect(value.statusAt(DateTime(2026, 11, 11, 8, 59)), EventStatus.upcoming);
    expect(value.statusAt(DateTime(2026, 11, 11, 9)), EventStatus.started);
    expect(value.statusAt(DateTime(2026, 11, 12)), EventStatus.ended);
  });
  test('跨天区间不会在午夜提前结束，结束时刻不再进行中', () {
    final value = event(
      date: day,
      start: DateTime(2026, 11, 11, 23),
      end: DateTime(2026, 11, 12, 1),
    );
    expect(value.statusAt(DateTime(2026, 11, 11, 22)), EventStatus.upcoming);
    expect(value.statusAt(DateTime(2026, 11, 11, 23)), EventStatus.ongoing);
    expect(value.statusAt(DateTime(2026, 11, 12)), EventStatus.ongoing);
    expect(value.statusAt(DateTime(2026, 11, 12, 1)), EventStatus.ended);
  });
  test('拒绝空标题和不完整或倒序时间', () {
    expect(() => Event(id: 'x', title: '  '), throwsArgumentError);
    expect(() => event(start: day), throwsArgumentError);
    expect(() => event(date: day, end: day), throwsArgumentError);
    expect(() => event(date: day, start: day, end: day), throwsArgumentError);
    expect(
      () => event(date: day, start: DateTime(2026, 11, 12)),
      throwsArgumentError,
    );
  });
}
