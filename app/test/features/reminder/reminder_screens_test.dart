import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/reminder_time/reminder_time.dart';
import 'package:todo_app/features/reminder/reminder_picker_dialog.dart';
import 'package:todo_app/features/reminder/reminder_strings.dart' as rm;
import 'package:todo_app/features/repeat/wheel.dart';

import '../quick_date/date_test_harness.dart';

/// 시계는 2026-12-24 12:00 (서울) 벽시계.
final DateTime now = d(2026, 12, 24, 12);

Future<List<List<String>?>> open(
  WidgetTester tester, {
  bool allDay = false,
  DateTime? start,
  DateTime? due,
  List<String> current = const [],
  List<String> recent = const [],
  int limit = 2,
  int proLimit = 5,
  Size size = const Size(420, 900),
  bool openTabNotice = false,
}) => openFrom<List<String>>(
  tester,
  (context) => showReminderPicker(
    context,
    isAllDay: allDay,
    start: start ?? (allDay ? d(2026, 12, 24) : d(2026, 12, 24, 16)),
    due: due,
    current: current,
    recent: recent,
    limit: limit,
    proLimit: proLimit,
    now: now,
    openTabNotice: openTabNotice,
  ),
  size: size,
);

/// 바퀴의 값을 [index] 로 옮긴다.
Future<void> spin(WidgetTester tester, String name, int index) async {
  final wheel = tester.widget<Wheel>(
    find.byWidgetPredicate((w) => w is Wheel && w.name == name),
  );
  wheel.onChanged(index);
  await tester.pumpAndSettle();
}

/// 「알림」 창의 체크된 줄 이름.
List<String> checkedRows(WidgetTester tester) => [
  for (final widget in tester.widgetList<Semantics>(find.byType(Semantics)))
    if (widget.properties.checked == true) widget.properties.label!,
];

List<String> rowNames(WidgetTester tester) => [
  for (final widget in tester.widgetList<Semantics>(find.byType(Semantics)))
    if (widget.properties.checked != null) widget.properties.label!,
];

void main() {
  group('§5.10.2 알림 선택 창', () {
    testWidgets('B §4.1 A37 웹은 「웹은 탭이 열려 있을 때만 알림」을 적고, 다른 곳은 적지 않는다', (
      tester,
    ) async {
      await open(tester, openTabNotice: true);
      expect(find.text('웹은 탭이 열려 있을 때만 알림'), findsOneWidget);
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      await open(tester);
      expect(find.text('웹은 탭이 열려 있을 때만 알림'), findsNothing);
    });

    testWidgets('§5.10.2 시간 지정(마감 없음): 없음 + 프리셋 5 + 사용자 설정. 5분 일찍 → -PT5M', (
      tester,
    ) async {
      final results = await open(tester);
      expect(rowNames(tester), [
        '없음',
        '정각에',
        '5분 일찍',
        '30분 일찍',
        '1시간 일찍',
        '하루 일찍',
      ]);
      expect(find.text(rm.customRow), findsOneWidget);
      expect(checkedRows(tester), ['없음']);
      await press(tester, '5분 일찍');
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
      expect(results.single, ['TRIGGER:-PT5M']);
    });

    testWidgets(
      '§5.10.2 종일: 당일에 (09:00)·하루 일찍·2일 전·3일 전·일주일 일찍. 하루 일찍 → -PT15H',
      (tester) async {
        final results = await open(tester, allDay: true);
        expect(rowNames(tester), [
          '없음',
          '당일에 (09:00)',
          '하루 일찍',
          '2일 전',
          '3일 전',
          '일주일 일찍',
        ]);
        await press(tester, '하루 일찍');
        await tester.tap(find.text('확인'));
        await tester.pumpAndSettle();
        expect(results.single, ['TRIGGER:-PT15H']);
      },
    );

    testWidgets('§5.10.2 「없음」+확인은 빈 목록, 「취소」는 null', (tester) async {
      final results = await open(tester, current: ['TRIGGER:PT0S']);
      await press(tester, '없음');
      expect(checkedRows(tester), ['없음']);
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
      expect(results.single, isEmpty);

      await tester.tap(find.text('열기'));
      await tester.pumpAndSettle();
      await press(tester, '5분 일찍');
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      expect(results.last, isNull);
    });

    testWidgets('§5.10.2 사용자 알림은 시간 순 자리에 체크, 최근 사용은 겹치지 않는 2개', (
      tester,
    ) async {
      await open(
        tester,
        current: ['TRIGGER:-PT5M', 'TRIGGER:-PT1H30M'],
        recent: [
          'TRIGGER:-PT5M',
          'TRIGGER:-PT15M',
          'TRIGGER:-P2D',
          'TRIGGER:-P3D',
        ],
      );
      expect(rowNames(tester), [
        '없음',
        '정각에',
        '5분 일찍',
        '30분 일찍',
        '1시간 일찍',
        '1시간 30분 일찍',
        '하루 일찍',
        '15분 일찍',
        '2일 일찍',
      ]);
      expect(checkedRows(tester), ['5분 일찍', '1시간 30분 일찍']);
      expect(find.text('최근 사용'), findsOneWidget);
    });

    testWidgets('§5.10.4 마감이 다른 시간 지정만 「끝날 때」 줄 → RELATED=END:PT0S', (
      tester,
    ) async {
      final results = await open(
        tester,
        start: d(2026, 12, 25, 9),
        due: d(2026, 12, 25, 11),
      );
      expect(rowNames(tester).last, '끝날 때');
      await press(tester, '끝날 때');
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
      expect(results.single, ['TRIGGER;RELATED=END:PT0S']);
    });

    testWidgets('§5.10.4 종일 기간과 마감 없는 할 일에는 끝 기준 줄이 없다', (tester) async {
      await open(
        tester,
        allDay: true,
        start: d(2026, 12, 25),
        due: d(2026, 12, 28),
      );
      expect(find.text('끝날 때'), findsNothing);
    });

    testWidgets('§5.10.1 무료: 셋째를 고르면 안내, 고른 것은 둘 그대로', (tester) async {
      final results = await open(tester);
      await press(tester, '정각에');
      await press(tester, '5분 일찍');
      await press(tester, '30분 일찍');
      expect(
        find.text(
          '죄송합니다. 알림의 개수 제한에 도달했습니다. 지금 업그레이드하여 할 일마다 최대 5개의 알림을 추가하세요.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('확인').last);
      await tester.pumpAndSettle();
      expect(checkedRows(tester), ['정각에', '5분 일찍']);
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
      expect(results.single, ['TRIGGER:PT0S', 'TRIGGER:-PT5M']);
    });

    testWidgets('§5.10.1 Pro: 여섯째 안내는 더 늘리라는 말이 없다', (tester) async {
      await open(tester, limit: 5);
      for (final name in ['정각에', '5분 일찍', '30분 일찍', '1시간 일찍', '하루 일찍']) {
        await press(tester, name);
      }
      await press(tester, '없음');
      expect(checkedRows(tester), ['없음']);
      expect(find.textContaining('제한'), findsNothing);
      for (final name in ['정각에', '5분 일찍', '30분 일찍', '1시간 일찍', '하루 일찍']) {
        await press(tester, name);
      }
      await press(tester, rm.customRow);
      await tester.tap(find.text('완료'));
      await tester.pumpAndSettle();
      expect(find.text('죄송합니다. 알림의 개수 제한에 도달했습니다.'), findsOneWidget);
    });

    testWidgets('§5.10.1 무료인데 이미 3개: 손대지 않은 확인은 그대로, 바꿔도 3개면 안내', (
      tester,
    ) async {
      const three = ['TRIGGER:PT0S', 'TRIGGER:-PT5M', 'TRIGGER:-PT30M'];
      final results = await open(tester, current: three);
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
      expect(results.single, three);
    });
  });

  group('§5.10.2 사용자 정의 바퀴', () {
    testWidgets('§5.10.2 시간 지정: 처음 15분과 미리보기, 1시간 30분 → -PT1H30M', (
      tester,
    ) async {
      final results = await open(tester);
      await press(tester, rm.customRow);
      expect(find.text(rm.customTitle), findsOneWidget);
      expect(find.text('2026. 12. 24.에 오후 3:45 알림'), findsOneWidget);
      expect(find.text(rm.startBasis), findsNothing);
      await spin(tester, '시', 1);
      await spin(tester, '분', 30);
      await tester.tap(find.text('완료'));
      await tester.pumpAndSettle();
      expect(checkedRows(tester), ['1시간 30분 일찍']);
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
      expect(results.single, ['TRIGGER:-PT1H30M']);
    });

    testWidgets('§5.10.2 14일 → -P14D, 지난 시각이면 만료 글', (tester) async {
      final results = await open(tester);
      await press(tester, rm.customRow);
      await spin(tester, '분', 0);
      await spin(tester, '일', 14);
      expect(find.text(rm.expired), findsOneWidget);
      await tester.tap(find.text('완료'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
      expect(results.single, ['TRIGGER:-P14D']);
    });

    testWidgets('§5.10.4 끝 기준 30분 전 → RELATED=END:-PT30M', (tester) async {
      final results = await open(
        tester,
        start: d(2026, 12, 25, 9),
        due: d(2026, 12, 25, 11),
      );
      await press(tester, rm.customRow);
      await press(tester, rm.endBasis);
      await spin(tester, '분', 30);
      expect(find.text('2026. 12. 25.에 오전 10:30 알림'), findsOneWidget);
      await tester.tap(find.text('완료'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
      expect(results.single, ['TRIGGER;RELATED=END:-PT30M']);
    });

    testWidgets(
      '§5.10.2 종일: 처음 1일 전 09:00, 2주 전 → -P13DT15H, 1일 전 09:30 → -PT14H30M',
      (tester) async {
        final results = await open(tester, allDay: true, start: d(2027, 1, 20));
        await press(tester, rm.customRow);
        expect(find.text(rm.daysTab), findsOneWidget);
        expect(find.text(rm.weeksTab), findsOneWidget);
        expect(find.text('2027. 1. 19.에 오전 9:00 알림'), findsOneWidget);
        await press(tester, rm.weeksTab);
        await spin(tester, rm.daysBeforeWheelName, 2);
        expect(find.text('2027. 1. 6.에 오전 9:00 알림'), findsOneWidget);
        await tester.tap(find.text('완료'));
        await tester.pumpAndSettle();
        await press(tester, rm.customRow);
        await spin(tester, '분', 30);
        await tester.tap(find.text('완료'));
        await tester.pumpAndSettle();
        expect(checkedRows(tester), ['1일 전 (09:30)', '2주 전 (09:00)']);
        await tester.tap(find.text('확인'));
        await tester.pumpAndSettle();
        expect(results.single, ['TRIGGER:-PT14H30M', 'TRIGGER:-P13DT15H']);
      },
    );

    testWidgets('§5.10.2 종일 당일 10:30 → PT10H30M, 오후 12시는 낮 12시', (
      tester,
    ) async {
      final results = await open(tester, allDay: true, start: d(2027, 1, 20));
      await press(tester, rm.customRow);
      await spin(tester, rm.daysBeforeWheelName, 0);
      await spin(tester, '시', 9);
      await spin(tester, '분', 30);
      expect(find.text('2027. 1. 20.에 오전 10:30 알림'), findsOneWidget);
      await spin(tester, '시', 11);
      await spin(tester, rm.amPmWheelName, 1);
      expect(find.text('2027. 1. 20.에 오후 12:30 알림'), findsOneWidget);
      await spin(tester, rm.amPmWheelName, 0);
      expect(find.text('2027. 1. 20.에 오전 12:30 알림'), findsOneWidget);
      await spin(tester, '시', 9);
      await tester.tap(find.text('완료'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
      expect(results.single, ['TRIGGER:PT10H30M']);
    });
  });

  group('§5.10.2 알림 화면의 크기와 글', () {
    for (final size in screenSizes) {
      testWidgets(
        '§5.10.2 ${size.width.toInt()}×${size.height.toInt()} 에서 넘치지 않는다',
        (tester) async {
          await open(
            tester,
            size: size,
            start: d(2026, 12, 25, 9),
            due: d(2026, 12, 25, 11),
            current: ['TRIGGER:-PT15M'],
            recent: ['TRIGGER:-PT2H', 'TRIGGER:-P2D'],
          );
          expect(tester.takeException(), isNull);
          await press(tester, rm.customRow);
          expect(tester.takeException(), isNull);
        },
      );
    }

    test('§5.10.2 사용자 알림의 글', () {
      String name(String text, {bool allDay = false}) =>
          rm.reminderName(ReminderTrigger.parse(text), isAllDay: allDay);
      expect(name('TRIGGER:-PT15M'), '15분 일찍');
      expect(name('TRIGGER:-PT60M'), '1시간 일찍');
      expect(name('TRIGGER:-P1W'), '1주 일찍');
      expect(name('TRIGGER:PT30M'), '30분 뒤');
      expect(name('TRIGGER;RELATED=END:PT0S'), '끝날 때');
      expect(name('TRIGGER;RELATED=END:-PT30M'), '30분 일찍 (끝 기준)');
      expect(name('TRIGGER:-PT15H', allDay: true), '하루 일찍');
      expect(name('TRIGGER:PT10H30M', allDay: true), '당일에 (10:30)');
      expect(name('TRIGGER:-P1M', allDay: true), '1개월 일찍');
    });
  });
}
