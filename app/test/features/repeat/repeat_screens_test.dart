import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/recurrence/custom_draft.dart';
import 'package:todo_app/core/rules/recurrence/preset.dart';
import 'package:todo_app/core/rules/recurrence/repeat_end.dart';
import 'package:todo_app/features/repeat/repeat_custom_screen.dart';
import 'package:todo_app/features/repeat/repeat_end_dialog.dart';
import 'package:todo_app/features/repeat/repeat_preset_dialog.dart';
import 'package:todo_app/features/repeat/repeat_strings.dart';

import '../quick_date/date_test_harness.dart';

void main() {
  /// 2026-12-24 는 목요일.
  final start = d(2026, 12, 24);

  group('§5.9.3 프리셋 목록', () {
    Future<List<Preset?>> open(
      WidgetTester tester, {
      Preset checked = Preset.none,
      bool simpleList = false,
    }) => openFrom<Preset>(
      tester,
      (context) => showRepeatPresetDialog(
        context,
        start: start,
        checked: checked,
        simpleList: simpleList,
      ),
    );

    testWidgets('§5.9.3 순서와 글, 체크 (캡처 35)', (tester) async {
      final semantics = tester.ensureSemantics();
      await open(tester, checked: Preset.weekly);
      final labels = [
        '없음',
        '매일',
        '매주 (목)',
        '매월 (24일)',
        '매년 (12월 24일)',
        '매주 평일 (월요일 - 금요일)',
        '공식 근무일',
        '매주 주말',
        '공식 휴일',
        '사용자 설정',
      ];
      var previous = double.negativeInfinity;
      for (final label in labels) {
        final y = tester.getTopLeft(find.bySemanticsLabel(label)).dy;
        expect(y, greaterThan(previous), reason: label);
        previous = y;
        expect(
          tester.getSemantics(find.bySemanticsLabel(label)),
          isSemantics(isChecked: label == '매주 (목)'),
          reason: label,
        );
      }
      semantics.dispose();
    });

    testWidgets('§5.9.3 「취소」는 null, 「없음」은 Preset.none', (tester) async {
      final semantics = tester.ensureSemantics();
      var results = await open(tester);
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      expect(results, [null]);
      results = await open(tester);
      await press(tester, '없음');
      expect(results, [Preset.none]);
      semantics.dispose();
    });

    testWidgets('§5.9.3 단순 목록은 주중·휴일 묶음이 없다', (tester) async {
      final semantics = tester.ensureSemantics();
      await open(tester, simpleList: true);
      expect(find.bySemanticsLabel('공식 휴일'), findsNothing);
      expect(find.bySemanticsLabel('매주 평일 (월요일 - 금요일)'), findsNothing);
      expect(find.bySemanticsLabel('사용자 설정'), findsOneWidget);
      semantics.dispose();
    });
  });

  group('§5.9.2 사용자 지정 화면', () {
    Future<List<CustomRepeatResult?>> open(
      WidgetTester tester, {
      String? rule,
      String? basis,
      Size size = const Size(420, 900),
    }) => openFrom<CustomRepeatResult>(
      tester,
      (context) => showCustomRepeatScreen(
        context,
        initial: CustomDraft.from(
          rule: rule,
          basis: basis,
          start: start,
          today: start,
        ),
        today: start,
      ),
      size: size,
    );

    testWidgets('§5.9.2 처음은 매주 목, 요일을 더하고 ✓ (캡처 36)', (tester) async {
      final semantics = tester.ensureSemantics();
      final results = await open(tester);
      expect(find.text('매주 목에'), findsOneWidget);
      expect(find.text('주말 건너뛰기'), findsNothing);
      await press(tester, '월요일');
      expect(find.text('매주 월, 목에'), findsOneWidget);
      await press(tester, '저장');
      expect(results.single!.rule!.rule, 'RRULE:FREQ=WEEKLY;BYDAY=MO,TH');
      expect(results.single!.rule!.basis, '0');
      semantics.dispose();
    });

    testWidgets('§5.9.2 ✕ 는 null', (tester) async {
      final semantics = tester.ensureSemantics();
      final results = await open(tester);
      await press(tester, '닫기');
      expect(results, [null]);
      semantics.dispose();
    });

    testWidgets('§5.9.2 휠에서 「개월」을 눌러 고르고 일자를 더한다 (캡처 37)', (tester) async {
      final semantics = tester.ensureSemantics();
      final results = await open(tester);
      await tester.tap(find.text('개월'));
      await tester.pumpAndSettle();
      expect(find.text('매월 24일일에'), findsOneWidget);
      await press(tester, '1일');
      await press(tester, '마지막 날');
      await press(tester, '저장');
      expect(
        results.single!.rule!.rule,
        'RRULE:FREQ=MONTHLY;BYMONTHDAY=1,24,-1',
      );
      semantics.dispose();
    });

    testWidgets('§5.9.2 On the …: 처음 값은 넷째 목, Workday 는 첫번째 평일', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final results = await open(
        tester,
        rule: 'RRULE:FREQ=MONTHLY;BYMONTHDAY=24',
        basis: '0',
      );
      await press(tester, 'On the ...');
      expect(find.text('매월 넷째목에'), findsOneWidget);
      await press(tester, 'Workday');
      expect(find.text('매월 첫번째 평일일에'), findsOneWidget);
      await press(tester, '저장');
      expect(results.single!.rule!.rule, 'RRULE:FREQ=MONTHLY;TT_WORKDAY=1');
      semantics.dispose();
    });

    testWidgets('§5.9.2 완료일 기준은 「매」·Year 가 없다 (캡처 38)', (tester) async {
      final semantics = tester.ensureSemantics();
      final results = await open(tester);
      await press(tester, '반복 유형 만기일별로 정렬하기');
      await tester.tap(find.text('완료 날짜별로 정렬하기'));
      await tester.pumpAndSettle();
      expect(find.text('완료 후 1주 지남'), findsOneWidget);
      expect(find.text('매'), findsNothing);
      expect(find.text('Year'), findsNothing);
      await press(tester, '저장');
      expect(results.single!.rule!.rule, 'RRULE:FREQ=WEEKLY');
      expect(results.single!.rule!.basis, '1');
      semantics.dispose();
    });

    testWidgets('§5.9.2 특정 날짜를 모두 지우고 ✓ 면 규칙이 없다 (캡처 39)', (tester) async {
      final semantics = tester.ensureSemantics();
      final results = await open(tester);
      await press(tester, '반복 유형 만기일별로 정렬하기');
      await tester.tap(find.text('특정 날짜별로 선택하여 검색하기'));
      await tester.pumpAndSettle();
      expect(find.text('1일이 선택되었습니다.'), findsOneWidget);
      // 지난 날은 고를 수 없다.
      await press(tester, '12월 23일');
      expect(find.text('1일이 선택되었습니다.'), findsOneWidget);
      await press(tester, '12월 26일');
      expect(find.text('2일이 선택되었습니다.'), findsOneWidget);
      await press(tester, '12월 26일');
      await press(tester, '12월 24일');
      expect(find.text('0일이 선택되었습니다.'), findsOneWidget);
      await press(tester, '저장');
      expect(results.single!.rule, isNull);
      semantics.dispose();
    });

    testWidgets('§5.9.2 매년 달 휠이 짧은 달을 지나가도 31일이 남는다', (tester) async {
      final semantics = tester.ensureSemantics();
      final results = await open(
        tester,
        rule: 'RRULE:FREQ=YEARLY;BYMONTH=12;BYMONTHDAY=31',
        basis: '0',
        size: const Size(420, 1600),
      );
      await tester.tap(find.text('10월'));
      await tester.pumpAndSettle();
      expect(find.text('매년 10월 31일에'), findsOneWidget);
      await press(tester, '저장');
      expect(
        results.single!.rule!.rule,
        'RRULE:FREQ=YEARLY;BYMONTH=10;BYMONTHDAY=31',
      );
      semantics.dispose();
    });

    testWidgets('세 폭(360·800·1280)에서 넘치지 않는다', (tester) async {
      for (final size in screenSizes) {
        for (final rule in [
          null,
          'RRULE:FREQ=MONTHLY;BYMONTHDAY=24',
          'RRULE:FREQ=MONTHLY;BYDAY=2TU',
          'RRULE:FREQ=YEARLY;BYMONTH=3;BYMONTHDAY=14',
        ]) {
          await open(tester, rule: rule, basis: '0', size: size);
          expect(tester.takeException(), isNull, reason: '$size $rule');
          await tester.pumpWidget(const SizedBox());
        }
      }
    });
  });

  group('§5.9.3 종료 창', () {
    Future<List<RepeatEnd?>> open(WidgetTester tester, {RepeatEnd? current}) =>
        openFrom<RepeatEnd>(
          tester,
          (context) => showRepeatEndDialog(
            context,
            rule: 'RRULE:FREQ=DAILY',
            taskDate: start,
            currentYear: 2026,
            current: current,
          ),
        );

    testWidgets('§5.9.3 처음은 날짜 쪽, 매일의 제안일은 +7일 (캡처 40)', (tester) async {
      final semantics = tester.ensureSemantics();
      final results = await open(tester);
      expect(
        tester.getSemantics(find.bySemanticsLabel('12월 31일')),
        isSemantics(isSelected: true),
      );
      // 할 일 날짜보다 이른 날은 고를 수 없다.
      await press(tester, '12월 23일');
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
      expect(results, [RepeatEndDate(d(2026, 12, 31))]);
      semantics.dispose();
    });

    testWidgets('§5.9.3 횟수는 처음 2이고 누른 값이 된다, 「취소」는 null (캡처 40b)', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      var results = await open(tester);
      await press(tester, '카운트로 종료');
      await tester.tap(find.text('3'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
      expect(results, [const RepeatEndCount(3)]);
      results = await open(tester, current: const RepeatEndCount(5));
      expect(
        tester.getSemantics(find.bySemanticsLabel('횟수')),
        isSemantics(value: '5'),
      );
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      expect(results, [null]);
      semantics.dispose();
    });
  });

  group('§5.9.3 종료 창의 처음 값이 바퀴 범위 밖일 때', () {
    for (final count in [1, 201]) {
      testWidgets('§5.9.3 $count회에서 바퀴를 안 움직이고 「확인」하면 $count회 그대로', (
        tester,
      ) async {
        final results = await openFrom<RepeatEnd>(
          tester,
          (context) => showRepeatEndDialog(
            context,
            rule: 'RRULE:FREQ=DAILY',
            taskDate: start,
            currentYear: 2026,
            current: RepeatEndCount(count),
          ),
        );
        await tester.tap(find.text('확인'));
        await tester.pumpAndSettle();
        expect(results, [RepeatEndCount(count)]);
      });
    }
  });

  group('§5.9.3 남은 1회에서 바퀴를 움직인 때', () {
    testWidgets('§5.9.3 고른 값이 된다', (tester) async {
      final results = await openFrom<RepeatEnd>(
        tester,
        (context) => showRepeatEndDialog(
          context,
          rule: 'RRULE:FREQ=DAILY',
          taskDate: start,
          currentYear: 2026,
          current: const RepeatEndCount(1),
        ),
      );
      await tester.tap(find.text('3'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
      expect(results, [const RepeatEndCount(3)]);
    });
  });

  group('§5.9.3 종료 창은 범위 밖의 처음 값을 바퀴에 보인다', () {
    for (final count in const [1, 201]) {
      testWidgets('§5.9.3 $count회면 바퀴의 값이 $count 다', (tester) async {
        final semantics = tester.ensureSemantics();
        await openFrom<RepeatEnd>(
          tester,
          (context) => showRepeatEndDialog(
            context,
            rule: 'RRULE:FREQ=DAILY;COUNT=$count',
            taskDate: start,
            currentYear: 2026,
            current: RepeatEndCount(count),
          ),
        );
        expect(
          tester.getSemantics(find.bySemanticsLabel('횟수')),
          isSemantics(value: '$count'),
        );
        semantics.dispose();
      });
    }

    testWidgets('§5.9.3 1회에서 2를 누르고 「확인」하면 2회', (tester) async {
      final results = await openFrom<RepeatEnd>(
        tester,
        (context) => showRepeatEndDialog(
          context,
          rule: 'RRULE:FREQ=DAILY;COUNT=1',
          taskDate: start,
          currentYear: 2026,
          current: const RepeatEndCount(1),
        ),
      );
      await tester.tap(find.text('2'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
      expect(results, [const RepeatEndCount(2)]);
    });
  });

  group('휠의 화면 읽기 조작', () {
    testWidgets('§5.9.3 올리기·내리기로 횟수를 바꾼다 (2 아래는 200)', (tester) async {
      final semantics = tester.ensureSemantics();
      final results = await openFrom<RepeatEnd>(
        tester,
        (context) => showRepeatEndDialog(
          context,
          rule: 'RRULE:FREQ=DAILY',
          taskDate: start,
          currentYear: 2026,
          current: const RepeatEndCount(2),
        ),
      );
      final wheel = find.bySemanticsLabel('횟수');
      tester.semantics.decrease(find.semantics.byLabel('횟수'));
      await tester.pumpAndSettle();
      expect(tester.getSemantics(wheel), isSemantics(value: '200'));
      tester.semantics.increase(find.semantics.byLabel('횟수'));
      await tester.pumpAndSettle();
      tester.semantics.increase(find.semantics.byLabel('횟수'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
      expect(results, [const RepeatEndCount(3)]);
      semantics.dispose();
    });
  });

  group('§5.9.3 화면의 반복 글', () {
    String text(String rule, {String basis = '2'}) =>
        repeatText(rule, basis, start: start, today: start);

    test('§5.9.3 프리셋은 이름, 종료 조건은 빼고 본다 (캡처 30c)', () {
      expect(text('RRULE:FREQ=DAILY;COUNT=5'), '매일');
      expect(text('RRULE:FREQ=WEEKLY;BYDAY=TH'), '매주 (목)');
    });

    test('§5.9.2 사용자 지정은 설명 글', () {
      expect(
        text('RRULE:FREQ=WEEKLY;INTERVAL=2;BYDAY=MO,WE', basis: '0'),
        '2주마다 월, 수에',
      );
      expect(text('RRULE:FREQ=MONTHLY', basis: '1'), '완료 후 1달 지남');
    });

    test('§5.9.3 종료 글', () {
      expect(endText(const RepeatEndCount(5), 2026), '5회 후 종료');
      expect(endText(RepeatEndDate(d(2027, 1, 3)), 2026), '2027년 1월 3일 종료');
    });
  });
}
