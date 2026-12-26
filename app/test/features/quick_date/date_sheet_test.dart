import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app_theme.dart';
import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/core/rules/quick_date/quick_date.dart';
import 'package:todo_app/core/rules/schedule/schedule_draft.dart';
import 'package:todo_app/features/quick_date/date_layout.dart';
import 'package:todo_app/features/quick_date/date_sheet.dart';

import 'date_test_harness.dart';

void main() {
  late ValueNotifier<bool> pro;
  late int settingsOpened;

  setUp(() {
    pro = ValueNotifier(true);
    settingsOpened = 0;
  });

  Future<List<DateSheetResult?>> open(
    WidgetTester tester, {
    ScheduleDraft? initial,
    bool fromQuickAdd = false,
    Size size = const Size(420, 900),
    Clock? clock,
    List<DateTime> exDates = const [],
  }) {
    final zones = testZones();
    return openFrom<DateSheetResult>(
      tester,
      (context) => showDateSheet(
        context,
        initial: initial ?? ScheduleDraft(),
        clock: clock ?? testClock(),
        zones: zones,
        pro: pro,
        onOpenSettings: () => settingsOpened++,
        fromQuickAdd: fromQuickAdd,
        exDates: exDates,
      ),
      size: size,
    );
  }

  ScheduleDraft saved(List<DateSheetResult?> results) =>
      (results.single! as DateSheetSaved).draft;

  group('§5.6 밤 11시대의 처음 시각', () {
    // 2026-12-24 23:30 (서울).
    Clock late() => FakeClock(DateTime.utc(2026, 12, 24, 14, 30));

    for (final (name, initial) in [
      ('날짜 없음', ScheduleDraft()),
      (
        '오늘 종일',
        ScheduleDraft(date: DateSpec(start: d(2026, 12, 24), isAllDay: true)),
      ),
    ]) {
      testWidgets('§5.6 $name: 「시간」을 그대로 확인해도 지난 시각이 되지 않는다', (tester) async {
        final semantics = tester.ensureSemantics();
        final results = await open(tester, initial: initial, clock: late());
        await press(tester, '시간 없음');
        await tester.tap(find.text('확인'));
        await tester.pumpAndSettle();
        await press(tester, '저장');
        expect(
          saved(results).date.start!.isAfter(d(2026, 12, 24, 23, 30)),
          isTrue,
        );
        semantics.dispose();
      });
    }
  });

  group('§5.9.2 사용자 설정을 안 바꾸고 ✓', () {
    testWidgets('§5.9.2 시트의 규칙과 기준이 그대로다', (tester) async {
      final semantics = tester.ensureSemantics();
      final initial = ScheduleDraft(
        date: DateSpec(start: d(2026, 12, 24), isAllDay: true),
        rule: 'RRULE:FREQ=DAILY;INTERVAL=2;TK_COMPLETEDCOUNT=3',
        basis: '0',
      );
      final results = await open(tester, initial: initial);
      final repeatRow = find.bySemanticsLabel(RegExp('^반복 (?!종료|지우기)'));
      await tester.ensureVisible(repeatRow);
      await tester.tap(repeatRow);
      await tester.pumpAndSettle();
      await press(tester, '사용자 설정');
      // 사용자 설정 화면의 ✓ (뒤에 시트의 ✓ 도 있어 마지막 것).
      await tester.tap(find.bySemanticsLabel('저장').last);
      await tester.pumpAndSettle();
      await press(tester, '저장');
      expect(saved(results), initial);
      semantics.dispose();
    });
  });

  testWidgets('§5.9.8 반복 기준만 바꿔도 옅은 회차가 제외 날짜를 무시한다', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(
      tester,
      initial: ScheduleDraft(
        date: DateSpec(start: d(2026, 12, 24), isAllDay: true),
        rule: 'RRULE:FREQ=DAILY',
        basis: '0',
      ),
      exDates: [d(2026, 12, 26)],
    );
    expect(find.bySemanticsLabel('12월 26일'), findsOneWidget);
    final repeatRow = find.bySemanticsLabel(RegExp('^반복 (?!종료|지우기)'));
    await tester.ensureVisible(repeatRow);
    await tester.tap(repeatRow);
    await tester.pumpAndSettle();
    await press(tester, '매일'); // 규칙은 그대로고 기준만 바뀐다
    expect(find.bySemanticsLabel('12월 26일, 반복 예정'), findsOneWidget);
    semantics.dispose();
  });

  group('§5.9.2 완료한 회차가 있는 「특정 날짜」', () {
    testWidgets('§5.9.2·Q182 날을 하나 더해도 시작일이 완료한 오늘로 돌아가지 않는다', (tester) async {
      final semantics = tester.ensureSemantics();
      final results = await open(
        tester,
        initial: ScheduleDraft(
          date: DateSpec(start: d(2026, 12, 30, 9)),
          rule: 'ERULE:NAME=CUSTOM;BYDATE=20261224,20261230',
          basis: '0',
        ),
      );
      final repeatRow = find.bySemanticsLabel(RegExp('^반복 (?!종료|지우기)'));
      await tester.ensureVisible(repeatRow);
      await tester.tap(repeatRow);
      await tester.pumpAndSettle();
      await press(tester, '사용자 설정');
      await press(tester, '12월 31일');
      await tester.tap(find.bySemanticsLabel('저장').last);
      await tester.pumpAndSettle();
      await press(tester, '저장');
      expect(
        saved(results).rule,
        'ERULE:NAME=CUSTOM;BYDATE=20261224,20261230,20261231',
      );
      expect(saved(results).date.start, d(2026, 12, 30, 9));
      semantics.dispose();
    });
  });

  group('§5.6 달력의 오늘과 지난 날 (캡처 61d·63)', () {
    Color? circle(WidgetTester tester, String label) {
      final box = tester.widget<Container>(
        find.descendant(
          of: find.bySemanticsLabel(label),
          matching: find.byType(Container),
        ),
      );
      return (box.decoration! as BoxDecoration).color;
    }

    testWidgets('§5.6 고르지 않은 오늘은 흰 원, 지난 날을 고르면 빨간 원', (tester) async {
      final semantics = tester.ensureSemantics();
      await open(tester);
      // 처음에는 오늘이 고른 날이다.
      expect(circle(tester, '12월 24일'), appPrimaryColor);
      await press(tester, '12월 10일');
      expect(circle(tester, '12월 10일'), calendarPastSelectedColor);
      expect(circle(tester, '12월 24일'), Colors.white);
      await press(tester, '12월 30일');
      expect(circle(tester, '12월 30일'), appPrimaryColor);
      semantics.dispose();
    });
  });

  group('§5.6 달력 시트', () {
    testWidgets('§5.6 날짜 없이 ✓ 면 오늘 종일, 삭제 단추는 없고 「알림」 줄은 「없음」이다', (tester) async {
      final semantics = tester.ensureSemantics();
      final results = await open(tester);
      expect(find.text('12월'), findsOneWidget);
      expect(find.bySemanticsLabel('날짜 삭제'), findsNothing);
      expect(find.bySemanticsLabel('알림 없음'), findsOneWidget);
      await press(tester, '저장');
      expect(
        saved(results).date,
        DateSpec(start: d(2026, 12, 24), isAllDay: true),
      );
      semantics.dispose();
    });

    testWidgets('§5.6 A42 달력은 일요일에서 시작한다', (tester) async {
      final semantics = tester.ensureSemantics();
      await open(tester);
      double x(Finder finder) => tester.getCenter(finder).dx;
      final sunday = x(find.text('일'));
      expect(sunday, lessThan(x(find.text('월'))));
      expect(x(find.text('월')), lessThan(x(find.text('토'))));
      // 2026-12-06 은 일요일, 12-05 는 토요일.
      expect(
        x(find.bySemanticsLabel('12월 6일')),
        moreOrLessEquals(sunday, epsilon: 1),
      );
      expect(
        x(find.bySemanticsLabel('12월 5일')),
        moreOrLessEquals(x(find.text('토')), epsilon: 1),
      );
      semantics.dispose();
    });

    testWidgets('§5.6 ✕ 는 아무것도 돌려주지 않는다', (tester) async {
      final semantics = tester.ensureSemantics();
      final results = await open(tester);
      await press(tester, '12월 30일');
      await press(tester, '닫기');
      expect(results, [null]);
      semantics.dispose();
    });

    testWidgets('§5.6 날을 고르고 다음 달로 넘긴다', (tester) async {
      final semantics = tester.ensureSemantics();
      final results = await open(tester);
      await press(tester, '다음 달');
      expect(find.text('2027년 1월'), findsOneWidget);
      await press(tester, '1월 5일');
      await press(tester, '저장');
      expect(saved(results).date.start, d(2027, 1, 5));
      semantics.dispose();
    });

    testWidgets('§4.5 「시간」은 다음 정시에서 여는 12시간 한국어 창, 「시간 지우기」는 종일', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final results = await open(tester);
      await press(tester, '시간 없음');
      expect(find.text('오전'), findsOneWidget);
      expect(find.text('오후'), findsOneWidget);
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('시간 오후 1:00'), findsOneWidget);
      await press(tester, '시간 지우기');
      expect(find.bySemanticsLabel('시간 없음'), findsOneWidget);
      await press(tester, '저장');
      expect(
        saved(results).date,
        DateSpec(start: d(2026, 12, 24), isAllDay: true),
      );
      semantics.dispose();
    });

    testWidgets('§5.9.3 「매일」과 「5회」 대신 「2회」: 줄 값·옅은 회차·지우기', (tester) async {
      final semantics = tester.ensureSemantics();
      final results = await open(tester);
      expect(find.bySemanticsLabel(RegExp('^반복 종료')), findsNothing);
      await press(tester, '반복 없음');
      await press(tester, '매일');
      expect(find.bySemanticsLabel('반복 매일'), findsOneWidget);
      expect(find.bySemanticsLabel('12월 25일, 반복 예정'), findsOneWidget);

      await press(tester, '반복 종료 없음');
      await press(tester, '카운트로 종료');
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('반복 종료 2회 후 종료'), findsOneWidget);
      expect(find.bySemanticsLabel('반복 매일'), findsOneWidget);
      expect(find.bySemanticsLabel('12월 25일, 반복 예정'), findsOneWidget);
      expect(find.bySemanticsLabel('12월 26일, 반복 예정'), findsNothing);

      await press(tester, '반복 종료 지우기');
      expect(find.bySemanticsLabel('12월 26일, 반복 예정'), findsOneWidget);
      await press(tester, '저장');
      expect(saved(results).rule, 'RRULE:FREQ=DAILY');
      expect(saved(results).basis, '2');
      expect(
        saved(results).date,
        DateSpec(start: d(2026, 12, 24), isAllDay: true),
      );
      semantics.dispose();
    });

    testWidgets('§5.9.3 A14b 「공식 휴일」의 2027년 2월 표시', (tester) async {
      final semantics = tester.ensureSemantics();
      await open(
        tester,
        initial: ScheduleDraft(
          date: DateSpec(start: d(2027, 2, 5), isAllDay: true),
        ),
      );
      await press(tester, '반복 없음');
      await press(tester, '공식 휴일');
      for (final day in [6, 7, 8, 9, 13, 14]) {
        expect(
          find.bySemanticsLabel('2월 $day일, 반복 예정'),
          findsOneWidget,
          reason: '$day',
        );
      }
      for (final day in [10, 11, 12]) {
        expect(find.bySemanticsLabel('2월 $day일'), findsOneWidget);
      }
      semantics.dispose();
    });

    testWidgets('§5.6 날짜가 있으면 「날짜 삭제」', (tester) async {
      final semantics = tester.ensureSemantics();
      final results = await open(
        tester,
        initial: ScheduleDraft(
          date: DateSpec(start: d(2026, 12, 30), isAllDay: true),
        ),
      );
      await press(tester, '날짜 삭제');
      expect(results.single, isA<DateSheetDeleted>());
      semantics.dispose();
    });

    testWidgets('§5.7 빠른 추가의 「오늘 저녁」은 17:00, 누르면 닫히지 않는다', (tester) async {
      final semantics = tester.ensureSemantics();
      final results = await open(tester, fromQuickAdd: true);
      await press(tester, '내일');
      expect(results, isEmpty);
      await press(tester, '오늘 저녁');
      await press(tester, '저장');
      expect(saved(results).date, DateSpec(start: d(2026, 12, 24, 17)));
      semantics.dispose();
    });

    testWidgets('세 폭(360·800·1280)에서 넘치지 않는다', (tester) async {
      final semantics = tester.ensureSemantics();
      for (final size in screenSizes) {
        await open(
          tester,
          initial: ScheduleDraft(
            date: DateSpec(start: d(2026, 12, 24, 16)),
            rule: 'RRULE:FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR',
            basis: '2',
          ),
          fromQuickAdd: true,
          size: size,
        );
        expect(tester.takeException(), isNull, reason: '$size');
        await press(tester, '지속 시간');
        expect(tester.takeException(), isNull, reason: '$size');
        await tester.pumpWidget(const SizedBox());
      }
      semantics.dispose();
    });
  });

  group('§4.5 밤 11시대의 지속 시간 탭', () {
    testWidgets('§4.5 날짜 있는 오늘 종일에서 하루 종일을 끄면 시작은 지난 시각이 아니고 끝은 다음 날', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final results = await open(
        tester,
        initial: ScheduleDraft(
          date: DateSpec(start: d(2026, 12, 24), isAllDay: true),
        ),
        clock: FakeClock(DateTime.utc(2026, 12, 24, 14, 30)),
      );
      await press(tester, '지속 시간');
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      await press(tester, '저장');
      expect(
        saved(results).date,
        DateSpec(start: d(2026, 12, 24, 23, 55), due: d(2026, 12, 25, 0, 55)),
      );
      semantics.dispose();
    });
  });

  group('§4.5 지속 시간 탭', () {
    testWidgets('§4.1 무료: 잠김 안내와 「설정 열기」, ✓ 없음, Pro 를 켜면 바로 풀린다', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      pro.value = false;
      final results = await open(tester);
      await press(tester, '지속 시간');
      expect(
        find.text('Pro 기능입니다.\n설정의 「Pro 사용」을 켜면 쓸 수 있습니다.'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('저장'), findsNothing);
      await tester.tap(find.text('하루 종일'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
      // 잠긴 탭의 「반복」 줄은 눌러도 창이 열리지 않는다.
      await tester.tap(find.text('반복'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('사용자 설정'), findsNothing);
      await press(tester, '설정 열기');
      expect(settingsOpened, 1);
      pro.value = true;
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('설정 열기'), findsNothing);
      expect(find.bySemanticsLabel('저장'), findsOneWidget);
      expect(results, isEmpty);
      semantics.dispose();
    });

    testWidgets('§4.5 마감 없는 시간 지정은 탭에 보이는 끝까지 저장하고, 「날짜」 탭의 ✓ 는 그대로', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final initial = ScheduleDraft(date: DateSpec(start: d(2026, 12, 24, 16)));
      var results = await open(tester, initial: initial);
      await press(tester, '저장');
      expect(saved(results).date, DateSpec(start: d(2026, 12, 24, 16)));
      await tester.pumpWidget(const SizedBox());
      results = await open(tester, initial: initial);
      await press(tester, '지속 시간');
      expect(find.text('지속 시간: 1시간'), findsOneWidget);
      await press(tester, '저장');
      expect(
        saved(results).date,
        DateSpec(start: d(2026, 12, 24, 16), due: d(2026, 12, 24, 17)),
      );
      semantics.dispose();
    });

    testWidgets('§4.5 여러 날 종일은 다음 날 00:00 까지', (tester) async {
      final semantics = tester.ensureSemantics();
      final results = await open(tester);
      await press(tester, '지속 시간');
      await press(tester, '끝 날짜 12월 24일 (목)');
      await press(tester, '12월 26일');
      expect(find.text('지속 시간: 3일'), findsOneWidget);
      await press(tester, '저장');
      expect(
        saved(results).date,
        DateSpec(start: d(2026, 12, 24), due: d(2026, 12, 27), isAllDay: true),
      );
      semantics.dispose();
    });

    testWidgets('§4.5 끝이 시작보다 이르면 안내가 보이고 ✓ 를 누를 수 없다', (tester) async {
      final semantics = tester.ensureSemantics();
      final results = await open(
        tester,
        initial: ScheduleDraft(
          date: DateSpec(start: d(2026, 12, 24, 9), due: d(2026, 12, 24, 11)),
        ),
      );
      await press(tester, '지속 시간');
      expect(find.text('지속 시간: 2시간'), findsOneWidget);
      await press(tester, '끝 날짜 12월 24일 (목)');
      await press(tester, '12월 23일');
      expect(find.text('끝이 시작보다 빠릅니다.'), findsOneWidget);
      await press(tester, '저장');
      expect(results, isEmpty);
      // 탭을 옮기면 고치다 만 값은 버리고 마지막으로 맞던 값이 남는다.
      await press(tester, '날짜');
      await press(tester, '저장');
      expect(
        saved(results).date,
        DateSpec(start: d(2026, 12, 24, 9), due: d(2026, 12, 24, 11)),
      );
      semantics.dispose();
    });
  });

  // 시각을 지우면 걸친 날만 남으므로(§5.6, 2026-12-26) 창이 열려 있는 동안의 길이는 이 기억이 되살린다.
  group('§5.6 지운 끝 시각 기억 (창이 열려 있는 동안만)', () {
    Future<void> pickNextHour(WidgetTester tester) async {
      await press(tester, '시간 없음');
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
    }

    test('§5.6 다시 넣은 시각에 지운 길이를 붙인다 — 저장 값에 끝이 남지 않아도', () {
      final morning = timedLength(
        DateSpec(start: d(2026, 12, 24, 9), due: d(2026, 12, 24, 11)),
      );
      final overnight = timedLength(
        DateSpec(start: d(2026, 12, 24, 22), due: d(2026, 12, 25, 1)),
      );
      expect(
        withRememberedLength(DateSpec(start: d(2026, 12, 24, 9)), morning),
        DateSpec(start: d(2026, 12, 24, 9), due: d(2026, 12, 24, 11)),
      );
      expect(
        withRememberedLength(DateSpec(start: d(2026, 12, 24, 22)), overnight),
        DateSpec(start: d(2026, 12, 24, 22), due: d(2026, 12, 25, 1)),
      );
    });

    testWidgets('§5.6 지우기 → 다른 시각 넣기 → 같은 길이', (tester) async {
      final semantics = tester.ensureSemantics();
      // 다음 정시는 13:00. 09:00~11:00 의 두 시간이 유지된다.
      final results = await open(
        tester,
        initial: ScheduleDraft(
          date: DateSpec(start: d(2026, 12, 24, 9), due: d(2026, 12, 24, 11)),
        ),
      );
      await press(tester, '시간 지우기');
      await pickNextHour(tester);
      await press(tester, '저장');
      expect(
        saved(results).date,
        DateSpec(start: d(2026, 12, 24, 13), due: d(2026, 12, 24, 15)),
      );
      semantics.dispose();
    });

    testWidgets('§5.6 지우고 날을 옮긴 뒤 「오늘 저녁」에도 같은 길이', (tester) async {
      final semantics = tester.ensureSemantics();
      final results = await open(
        tester,
        initial: ScheduleDraft(
          date: DateSpec(start: d(2026, 12, 24, 22), due: d(2026, 12, 25, 1)),
        ),
        fromQuickAdd: true,
      );
      await press(tester, '시간 지우기');
      await press(tester, '12월 30일');
      await press(tester, '오늘 저녁');
      await press(tester, '저장');
      expect(
        saved(results).date,
        DateSpec(start: d(2026, 12, 24, 17), due: d(2026, 12, 24, 20)),
      );
      semantics.dispose();
    });

    // Q214 (2026-12-25 사람 결정): 「지속 시간」 탭의 「하루 종일」을 끄는 것도 시각을 다시 넣는 길이다.
    for (final (name, start, due, savedDue) in [
      ('09:00~11:00', d(2026, 12, 24, 9), d(2026, 12, 24, 11), 15),
      ('22:00~다음 날 01:00', d(2026, 12, 24, 22), d(2026, 12, 25, 1), 16),
    ]) {
      testWidgets('§5.6·Q214 $name: 지운 뒤 「하루 종일」을 끄면 지운 길이가 돌아온다', (tester) async {
        final semantics = tester.ensureSemantics();
        final results = await open(
          tester,
          initial: ScheduleDraft(date: DateSpec(start: start, due: due)),
        );
        await press(tester, '시간 지우기');
        await press(tester, '지속 시간');
        await tester.tap(find.byType(Switch));
        await tester.pumpAndSettle();
        await press(tester, '저장');
        expect(
          saved(results).date,
          DateSpec(start: d(2026, 12, 24, 13), due: d(2026, 12, 24, savedDue)),
        );
        semantics.dispose();
      });
    }

    testWidgets('§5.6·Q214 지운 뒤 「지속 시간」에서 날을 고치면 지운 길이는 버린다', (tester) async {
      final semantics = tester.ensureSemantics();
      final results = await open(
        tester,
        initial: ScheduleDraft(
          date: DateSpec(start: d(2026, 12, 24, 9), due: d(2026, 12, 24, 11)),
        ),
      );
      await press(tester, '시간 지우기');
      await press(tester, '지속 시간');
      await press(tester, '끝 날짜 12월 24일 (목)');
      await press(tester, '12월 25일');
      await press(tester, '끝 날짜 12월 25일 (금)');
      await press(tester, '12월 24일');
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      await press(tester, '저장');
      expect(
        saved(results).date,
        DateSpec(start: d(2026, 12, 24, 13), due: d(2026, 12, 24, 14)),
      );
      semantics.dispose();
    });

    // 2026-12-26 사람 승인: 시각을 지우면 걸친 날만 종일로 남는다 (§5.6).
    for (final (name, start, due, expected) in [
      (
        '09:00~11:00 은 하루',
        d(2026, 12, 24, 9),
        d(2026, 12, 24, 11),
        DateSpec(start: d(2026, 12, 24), isAllDay: true),
      ),
      (
        '22:00~다음 날 01:00 은 이틀',
        d(2026, 12, 24, 22),
        d(2026, 12, 25, 1),
        DateSpec(
          start: d(2026, 12, 24),
          due: d(2026, 12, 26),
          isAllDay: true,
        ),
      ),
    ]) {
      testWidgets('§5.6 「시간 지우기」 뒤 저장: $name', (tester) async {
        final semantics = tester.ensureSemantics();
        final results = await open(
          tester,
          initial: ScheduleDraft(date: DateSpec(start: start, due: due)),
        );
        await press(tester, '시간 지우기');
        await press(tester, '저장');
        expect(saved(results).date, expected);
        semantics.dispose();
      });
    }

    // Q214 와의 관계: 걸친 날만 남긴 뒤에도 창이 열려 있으면 지운 길이가 돌아온다.
    for (final (name, start, due) in [
      ('09:00~이틀 뒤 11:00', d(2026, 12, 24, 9), d(2026, 12, 26, 11)),
      ('11:00~이틀 뒤 09:00', d(2026, 12, 24, 11), d(2026, 12, 26, 9)),
      ('09:00~다음 날 00:00', d(2026, 12, 24, 9), d(2026, 12, 25)),
    ]) {
      for (final viaSwitch in [false, true]) {
        testWidgets('§5.6·Q214 $name: 지운 뒤 '
            '${viaSwitch ? '「하루 종일」을 끄면' : '시각을 넣으면'} 지운 길이가 돌아온다', (tester) async {
          final semantics = tester.ensureSemantics();
          final results = await open(
            tester,
            initial: ScheduleDraft(date: DateSpec(start: start, due: due)),
          );
          await press(tester, '시간 지우기');
          if (viaSwitch) {
            await press(tester, '지속 시간');
            await tester.tap(find.byType(Switch));
            await tester.pumpAndSettle();
          } else {
            await pickNextHour(tester);
          }
          await press(tester, '저장');
          final date = saved(results).date;
          expect(date.isAllDay, isFalse);
          expect(date.start, d(2026, 12, 24, 13));
          expect(date.due!.difference(date.start!), due.difference(start));
          semantics.dispose();
        });
      }
    }

    testWidgets('§5.6 저장하고 닫으면 잊는다', (tester) async {
      final semantics = tester.ensureSemantics();
      var results = await open(
        tester,
        initial: ScheduleDraft(
          date: DateSpec(start: d(2026, 12, 24, 9), due: d(2026, 12, 24, 11)),
        ),
      );
      await press(tester, '시간 지우기');
      await press(tester, '저장');
      await tester.pumpWidget(const SizedBox());
      // 하루짜리 종일(마감 없음)로 저장된 할 일을 다시 연 것. 지운 길이를 기억하지 않는다.
      results = await open(
        tester,
        initial: ScheduleDraft(
          date: DateSpec(start: d(2026, 12, 24), isAllDay: true),
        ),
      );
      await pickNextHour(tester);
      await press(tester, '저장');
      expect(saved(results).date, DateSpec(start: d(2026, 12, 24, 13)));
      semantics.dispose();
    });

    testWidgets('§5.6 마감이 없던 시각은 지웠다 넣어도 마감이 생기지 않는다', (tester) async {
      final semantics = tester.ensureSemantics();
      final results = await open(
        tester,
        initial: ScheduleDraft(date: DateSpec(start: d(2026, 12, 24, 9))),
      );
      await press(tester, '시간 지우기');
      await pickNextHour(tester);
      await press(tester, '저장');
      expect(saved(results).date, DateSpec(start: d(2026, 12, 24, 13)));
      semantics.dispose();
    });
  });
}
