import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:todo_app/core/clock/time_zone_database.dart';
import 'package:todo_app/core/clock/time_zones.dart';
import 'package:todo_app/core/rules/quick_date/quick_date.dart';
import 'package:todo_app/core/rules/quick_date/quick_date_popup.dart';

DateTime d(int m, int day, [int h = 0, int min = 0]) =>
    DateTime.utc(2026, m, day, h, min);

void main() {
  late TimeZones zones;
  // 2026-12-24 (목) 정오(서울).
  final now = DateTime.utc(2026, 12, 24, 3);

  setUpAll(() {
    ensureTimeZoneDatabase();
    final seoul = tz.getLocation('Asia/Seoul');
    zones = FakeTimeZones(appZone: seoul, deviceZone: seoul);
  });

  QuickCell cell(QuickDateMode mode, String value) =>
      popupCells(mode).firstWhere((c) => c.value == value);

  group('§5.6 빠른 지정 팝업', () {
    test('§5.6 기본 모드는 6칸, 빈 칸은 없다 (캡처 31)', () {
      expect(popupCells(QuickDateMode.basic).map((c) => c.value), [
        'today',
        'tomorrow',
        'nextMonday',
        'pick',
        'skip',
        'clear',
      ]);
      expect(
        popupCells(
          QuickDateMode.advanced,
        ).any((c) => c.kind == QuickCellKind.none),
        isFalse,
      );
    });

    test('§7.4 저장된 모드 글자, 모르면 기본', () {
      expect(QuickDateMode.fromSetting('advanced'), QuickDateMode.advanced);
      expect(QuickDateMode.fromSetting('basic'), QuickDateMode.basic);
      expect(QuickDateMode.fromSetting(null), QuickDateMode.basic);
    });

    test('§5.6 시각 칸: 설정이 없으면 09·13·17·20시', () {
      const none = SmartTimeSettings();
      expect(timeCellMinute('morning', none), 9 * 60);
      expect(timeCellMinute('afternoon', none), 13 * 60);
      expect(timeCellMinute('evening', none), 17 * 60);
      expect(
        timeCellMinute('evening', const SmartTimeSettings(evening: 1200)),
        1200,
      );
    });

    test('§5.6 흐려지는 칸', () {
      final empty = const DateSpec();
      final allDay = DateSpec(start: d(12, 24), isAllDay: true);
      final timed = DateSpec(start: d(12, 24, 16));
      bool enabled(QuickCell c, DateSpec s, {bool canSkip = false}) =>
          quickCellEnabled(c, current: s, canSkip: canSkip);

      final clear = cell(QuickDateMode.basic, 'clear');
      expect(enabled(clear, empty), isFalse);
      expect(enabled(clear, allDay), isTrue);
      final skip = cell(QuickDateMode.basic, 'skip');
      expect(enabled(skip, allDay), isFalse);
      expect(enabled(skip, allDay, canSkip: true), isTrue);
      final plus = cell(QuickDateMode.advanced, '+10M');
      expect(enabled(plus, empty), isFalse);
      expect(enabled(plus, allDay), isFalse);
      expect(enabled(plus, timed), isTrue);
    });

    DateSpec? press(QuickCell c, DateSpec current) =>
        quickCellDate(c, current: current, now: now, zones: zones);

    test('§5.6 오늘·내일·다음 월요일은 시각을 유지한다', () {
      final timed = DateSpec(start: d(12, 30, 16));
      expect(
        press(cell(QuickDateMode.basic, 'today'), timed)!.start,
        d(12, 24, 16),
      );
      expect(
        press(cell(QuickDateMode.basic, 'tomorrow'), timed)!.start,
        d(12, 25, 16),
      );
      expect(
        press(cell(QuickDateMode.basic, 'nextMonday'), timed)!.start,
        d(12, 28, 16),
      );
    });

    test('§5.6 「날짜 선택」·「반복 건너뛰기」·「삭제」는 값을 만들지 않는다', () {
      final s = DateSpec(start: d(12, 24), isAllDay: true);
      for (final value in const ['pick', 'skip', 'clear']) {
        expect(press(cell(QuickDateMode.basic, value), s), isNull);
      }
    });

    test('§5.6 고급 모드의 시각·상대 시간', () {
      final allDay = DateSpec(start: d(12, 30), isAllDay: true);
      final timed = DateSpec(start: d(12, 30, 16));
      expect(
        press(cell(QuickDateMode.advanced, 'morning'), allDay),
        DateSpec(start: d(12, 30, 9)),
      );
      expect(
        press(cell(QuickDateMode.advanced, 'none'), timed),
        DateSpec(start: d(12, 30), isAllDay: true),
      );
      expect(
        press(cell(QuickDateMode.advanced, '+60M'), timed)!.start,
        d(12, 30, 17),
      );
    });
  });
}
