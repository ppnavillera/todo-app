/// 「지속 시간」 탭의 시작~끝 — spec.md §4.5. 종일이면 마지막 날까지, 저장은 「마지막 날 다음 날 00:00」(배타적)이다 [추정].
library;

import '../policies/policies.dart';
import '../quick_date/quick_date.dart';
import '../time/wall_clock.dart';

class DurationFields {
  const DurationFields({
    required this.allDay,
    required this.start,
    required this.end,
    required this.defaultStartMinute,
  });

  /// [date] 에서. 날짜가 없으면 [defaultDay]. 시각이 없는 쪽을 시간 지정으로 바꿀 때의 시작 시각은 [defaultStartMinute] 다.
  factory DurationFields.from(
    DateSpec date, {
    required DateTime defaultDay,
    required int defaultStartMinute,
  }) {
    final start = date.start;
    final due = date.due;
    if (start == null) {
      final from = _at(defaultDay, defaultStartMinute);
      return DurationFields(
        allDay: durationTabAllDayWhenUndated,
        start: durationTabAllDayWhenUndated ? startOfDay(defaultDay) : from,
        end: durationTabAllDayWhenUndated
            ? startOfDay(defaultDay)
            : from.add(durationDefaultLength),
        defaultStartMinute: defaultStartMinute,
      );
    }
    if (date.isAllDay) {
      final last = due == null
          ? startOfDay(start)
          : startOfDay(due.subtract(const Duration(milliseconds: 1)));
      return DurationFields(
        allDay: true,
        start: startOfDay(start),
        end: last.isBefore(startOfDay(start)) ? startOfDay(start) : last,
        defaultStartMinute: defaultStartMinute,
      );
    }
    return DurationFields(
      allDay: false,
      start: start,
      end: due ?? start.add(durationDefaultLength),
      defaultStartMinute: defaultStartMinute,
    );
  }

  final bool allDay;

  /// 종일이면 첫날 0시, 아니면 시작 벽시계.
  final DateTime start;

  /// 종일이면 **마지막 날** 0시(포함), 아니면 끝 벽시계.
  final DateTime end;
  final int defaultStartMinute;

  static DateTime _at(DateTime day, int minute) =>
      DateTime.utc(day.year, day.month, day.day, minute ~/ 60, minute % 60);

  int get startMinute => start.hour * 60 + start.minute;
  int get endMinute => end.hour * 60 + end.minute;

  /// 끝이 시작보다 이르면 저장할 수 없다.
  bool get isValid => !end.isBefore(start);

  /// 시작 날을 바꾼다. 끝은 옮기지 않는다.
  DurationFields withStartDay(DateTime day) =>
      _copy(start: _at(day, startMinute));

  DurationFields withEndDay(DateTime day) => _copy(end: _at(day, endMinute));

  DurationFields withStartMinute(int minute) =>
      _copy(start: _at(start, minute));

  DurationFields withEndMinute(int minute) => _copy(end: _at(end, minute));

  /// 끝을 시작 + [length] 로 둔다 (시간 지정에만 쓴다).
  DurationFields withLength(Duration length) => _copy(end: start.add(length));

  DurationFields withAllDay(bool value) {
    if (value == allDay) {
      return this;
    }
    if (value) {
      final first = startOfDay(start);
      // 0시에 끝나면 그 전 날이 마지막 날이다.
      final last = end.isAfter(start)
          ? startOfDay(end.subtract(const Duration(milliseconds: 1)))
          : startOfDay(end);
      return _copy(allDay: true, start: first, end: last);
    }
    final from = _at(start, defaultStartMinute);
    final sameDay = startOfDay(start) == startOfDay(end);
    return _copy(
      allDay: false,
      start: from,
      end: sameDay
          ? from.add(durationDefaultLength)
          : _at(end, defaultStartMinute).add(durationDefaultLength),
    );
  }

  DateSpec toDateSpec() {
    if (!allDay) {
      return DateSpec(start: start, due: end);
    }
    return DateSpec(
      start: start,
      due: end == start ? null : addDays(end, 1),
      isAllDay: true,
    );
  }

  DurationFields _copy({bool? allDay, DateTime? start, DateTime? end}) =>
      DurationFields(
        allDay: allDay ?? this.allDay,
        start: start ?? this.start,
        end: end ?? this.end,
        defaultStartMinute: defaultStartMinute,
      );
}
