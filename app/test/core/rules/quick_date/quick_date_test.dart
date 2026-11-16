import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:todo_app/core/clock/time_zones.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/core/rules/quick_date/quick_date.dart';
import 'package:todo_app/core/rules/time/wall_clock.dart';

import '../../../support/shared_cases.dart';
import '../../../support/zones.dart';

DateSpec? specOf(Object? json) {
  if (json == null) return null;
  final m = (json as Map).cast<String, dynamic>();
  return DateSpec(
    start: m['start'] == null ? null : parseWall(m['start'] as String),
    due: m['due'] == null ? null : parseWall(m['due'] as String),
    isAllDay: (m['allDay'] ?? false) as bool,
  );
}

String? w(DateTime? v) => v == null ? null : formatWall(v);

({DateTime now, TimeZones zones}) context(SharedCase c, tz.Location zone) {
  final appName = c.input['appZone'] as String?;
  final deviceName = c.input['deviceZone'] as String?;
  final app = appName == null ? zone : zoneOf(appName);
  final device = deviceName == null ? zone : zoneOf(deviceName);
  final zones = FakeTimeZones(appZone: app, deviceZone: device);
  final now = c.input['nowUtc'] != null
      ? parseWall(c.input['nowUtc'] as String)
      : instantOf(parseWall(c.input['now'] as String), app);
  return (now: now, zones: zones);
}

WeekStartDay weekStartOf(SharedCase c) => c.input['weekStart'] == null
    ? defaultWeekStartDay
    : WeekStartDay.fromSetting(c.input['weekStart'] as int)!;

QuickDateValue valueOf(String name) => QuickDateValue.values.byName(name);

void expectSpec(DateSpec r, SharedCase c) => expect(
  [w(r.start), w(r.due), r.isAllDay],
  [c.expect['start'], c.expect['due'], c.expect['allDay']],
);

void main() {
  initZones();

  runCases('s5_6_quick_date.json', '§5.6 날짜 빠른 지정 (shared-testdata)', (
    c,
    zone,
  ) {
    final ctx = context(c, zone);
    final op = c.input['op'] as String;
    final weekStart = weekStartOf(c);
    final adjust = (c.input['adjust'] ?? pastWeekdayAdjust) as bool;
    switch (op) {
      case 'date':
        final d = quickDate(
          valueOf(c.input['value'] as String),
          now: ctx.now,
          zones: ctx.zones,
          weekStart: weekStart,
          adjustPastWeekday: adjust,
        );
        expect(formatWall(d), '${c.expect['date']}T00:00');
      case 'dateTwoZones':
        for (final name in [
          'today',
          'tomorrow',
          'saturday',
          'sunday',
          'nextMonday',
        ]) {
          final d = quickDate(
            valueOf(name),
            now: ctx.now,
            zones: ctx.zones,
            weekStart: weekStart,
          );
          expect(formatWall(d), '${c.expect[name]}T00:00', reason: name);
        }
      case 'applyDate':
        final d = quickDate(
          valueOf(c.input['value'] as String),
          now: ctx.now,
          zones: ctx.zones,
          weekStart: weekStart,
          adjustPastWeekday: adjust,
        );
        expectSpec(
          applyDate(specOf(c.input['current']) ?? const DateSpec(), d),
          c,
        );
      case 'applySmart':
        final start = smartTimeStart(
          SmartTime.values.byName(c.input['smart'] as String),
          now: ctx.now,
          zones: ctx.zones,
        )!;
        expectSpec(
          applyDayAt(
            specOf(c.input['current'])!,
            start,
            start.hour * 60 + start.minute,
          ),
          c,
        );
      case 'applyNoTime':
        expectSpec(
          applyNoTime(
            specOf(c.input['current'])!,
            now: ctx.now,
            zones: ctx.zones,
          ),
          c,
        );
      case 'clear':
        expectSpec(clearDate(specOf(c.input['current'])!), c);
      default:
        fail('모르는 op: $op');
    }
  });

  group('§5.6 구성: 기본 9칸·고급 12칸 [확인]', () {
    test('§5.6 기본 9칸: 오늘, 내일, 다음 월요일, 다른 날짜 고르기, 반복 건너뛰기, 날짜 지우기, 빈 칸 3개', () {
      expect(basicCells.length, 9);
      expect(
        [for (final c in basicCells) c.value],
        [
          'today',
          'tomorrow',
          'nextMonday',
          'pick',
          'skip',
          'clear',
          '',
          '',
          '',
        ],
      );
      expect(basicCells.where((c) => c.kind == QuickCellKind.none).length, 3);
    });

    test('§5.6 고급 12칸: 시각 4(없음·09:00·오후·저녁) + 뒤로 미루기 4 + 앞당기기 4', () {
      expect(advancedCells.length, 12);
      expect(
        advancedCells.where((c) => c.kind == QuickCellKind.time).length,
        4,
      );
      expect(
        [for (final c in advancedCells.skip(4)) c.value],
        ['+10M', '+60M', '+180M', '+1440M', '-10M', '-60M', '-180M', '-1440M'],
      );
      expect(QuickCellKind.values.length, 6);
    });

    test(
      '§5.6 [미확인] 고급 칸 계산은 기본 모드 규칙과 같게 (정책 quickDateAdvancedSameAsBasic)',
      () {
        expect(advancedCellsFollowBasicRules, quickDateAdvancedSameAsBasic);
        final current = DateSpec(
          start: parseWall('2026-10-21T09:00'),
          due: parseWall('2026-10-21T11:00'),
        );
        final r = applyRelative(current, 60);
        expect(
          [w(r.start), w(r.due)],
          ['2026-10-21T10:00', '2026-10-21T12:00'],
        );
        final back = applyRelative(current, -1440);
        expect(
          [w(back.start), w(back.due)],
          ['2026-10-20T09:00', '2026-10-20T11:00'],
        );
        // 날짜가 없거나 종일이면 규칙이 정하지 않은 입력이라 그대로 (Q47).
        expect(applyRelative(const DateSpec(), 60), const DateSpec());
      },
    );

    test('§5.6 시각 칸: 시간 지정 시작 날짜에 시·분을 붙이고 길이를 유지', () {
      final zones = FakeTimeZones(
        appZone: zoneOf(seoul),
        deviceZone: zoneOf(seoul),
      );
      final current = DateSpec(
        start: parseWall('2026-10-21T09:00'),
        due: parseWall('2026-10-21T10:00'),
      );
      final r = applyTimeOfDay(
        current,
        13 * 60,
        now: DateTime.utc(2026, 10, 21),
        zones: zones,
      );
      expect([w(r.start), w(r.due)], ['2026-10-21T13:00', '2026-10-21T14:00']);
    });
  });

  group('§5.6 Q39 주 시작 요일은 일·월·토 세 가지만 받는다', () {
    test('§5.6 Q39 같은 날이라도 주 시작 요일에 따라 「일요일」이 달라진다 (기본값은 policies 상수)', () {
      final zones = FakeTimeZones(
        appZone: zoneOf(seoul),
        deviceZone: zoneOf(seoul),
      );
      final now = instantOf(parseWall('2026-10-21T10:00'), zoneOf(seoul));
      String sun(WeekStartDay s) => formatWall(
        quickDate(QuickDateValue.sunday, now: now, zones: zones, weekStart: s),
      );
      expect(sun(WeekStartDay.sunday), '2026-10-18T00:00');
      expect(sun(WeekStartDay.monday), '2026-10-25T00:00');
      expect(sun(WeekStartDay.saturday), '2026-10-18T00:00');
      expect(sun(defaultWeekStartDay), sun(WeekStartDay.sunday));
    });
  });
}
