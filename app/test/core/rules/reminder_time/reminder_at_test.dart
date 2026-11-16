import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/reminder_time/reminder_time.dart';
import 'package:todo_app/core/rules/time/wall_clock.dart';

import '../../../support/shared_cases.dart';
import '../../../support/zones.dart';

DateTime? wall(Object? v) => v == null ? null : parseWall(v as String);

void main() {
  initZones();

  runCases('s5_10_3_reminder_at.json', '§5.10.1 §5.10.3 알림 표현·알림 시각 (shared-testdata)', (c, zone) {
    if (c.input['op'] == 'trigger') {
      expect(ReminderTrigger.parse(c.input['text'] as String).format(), c.expect['format']);
      return;
    }
    final at = reminderAt(
      ReminderTrigger.parse(c.input['trigger'] as String),
      start: wall(c.input['start']),
      due: wall(c.input['due']),
      isAllDay: c.input['allDay'] as bool,
    );
    expect(at == null ? null : formatWall(at), c.expect['at']);
  });

  group('§5.10.1 알림 표현 세부', () {
    test('§5.10.1 방향·단위·기준을 담는다', () {
      final t = ReminderTrigger.parse('TRIGGER;RELATED=END:-P1DT9H');
      expect([t.before, t.days, t.hours, t.relatedEnd], [true, 1, 9, true]);
      expect(ReminderTrigger.onTime.format(), 'TRIGGER:PT0S');
    });

    test('§5.10.3 근사 밀리초(년 365일·월 30일·주 7일)는 식별에만 쓴다 (알림 시각 계산은 달력 기준)', () {
      expect(ReminderTrigger.parse('TRIGGER:-P1W').approxMillis, -7 * 86400000);
      expect(ReminderTrigger.parse('TRIGGER:-P1M').approxMillis, -30 * 86400000);
      expect(ReminderTrigger.parse('TRIGGER:-P1Y').approxMillis, -365 * 86400000);
      expect(ReminderTrigger.parse('TRIGGER:-P7D').sameAs(ReminderTrigger.parse('TRIGGER:-P1W')), isTrue);
      expect(ReminderTrigger.parse('TRIGGER:-PT24H').sameAs(ReminderTrigger.parse('TRIGGER:-P1D')), isTrue);
      expect(ReminderTrigger.parse('TRIGGER;RELATED=END:-P1D').sameAs(ReminderTrigger.parse('TRIGGER:-P1D')), isFalse);
    });
  });

  group('§5.10.4 끝 기준 알림을 허용하는 조건', () {
    final s = parseWall('2026-10-21T09:00');
    final d = parseWall('2026-10-21T11:00');

    test('§5.10.4 시작과 마감이 둘 다 있고 서로 다르고 종일이 아닐 때만 허용', () {
      expect(endAnchorAllowed(start: s, due: d, isAllDay: false), isTrue);
    });

    test('§5.10.4 시작 = 마감, 마감 없음, 시작 없음, 종일이면 불허', () {
      expect(endAnchorAllowed(start: s, due: s, isAllDay: false), isFalse);
      expect(endAnchorAllowed(start: s, due: null, isAllDay: false), isFalse);
      expect(endAnchorAllowed(start: null, due: d, isAllDay: false), isFalse);
      expect(endAnchorAllowed(start: s, due: d, isAllDay: true), isFalse);
    });
  });

  runCases('s5_10_5_recurring_reminders.json', '§5.10.5 반복 할 일의 알림 (shared-testdata)', (c, zone) {
    final list = recurringReminders(
      reminders: (c.input['reminders'] as List).cast<String>(),
      ruleText: c.input['rule'] as String,
      start: wall(c.input['start']),
      due: wall(c.input['due']),
      today: wall(c.input['today'])!,
    );
    expect([for (final r in list) formatWall(r.at)], (c.expect['at'] as List).cast<String>());
  });

  test('§5.10.5 4번: 할 일 길이 = 끝 시각 − 시작, 종일이면 마감 − 24시간, 마감이 없으면 0 (끝 기준 알림 시각이 달라짐)', () {
    List<String> run({DateTime? due, bool allDay = false, required DateTime start}) => [
          for (final r in recurringReminders(
            reminders: const ['TRIGGER;RELATED=END:PT0S'],
            ruleText: 'FREQ=DAILY',
            start: start,
            due: due,
            isAllDay: allDay,
            today: parseWall('2026-10-21T08:00'),
          ).take(1))
            formatWall(r.at),
        ];
    final s = parseWall('2026-10-21T09:00');
    expect(run(start: s, due: parseWall('2026-10-21T10:30')), ['2026-10-21T10:30']);
    expect(run(start: s, due: null), ['2026-10-21T09:00']);
    expect(run(start: parseWall('2026-10-21T00:00'), due: parseWall('2026-10-23T00:00'), allDay: true), ['2026-10-22T00:00']);
  });
}
