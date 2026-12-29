import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/quick_date/quick_date.dart';
import 'package:todo_app/core/rules/schedule/schedule_draft.dart';
import 'package:todo_app/features/quick_date/date_sheet.dart';

import 'date_test_harness.dart';

/// 「지속 시간」 탭에서 알림만 고르면 마감을 저장하지 않는다 (spec §5.10, Q259).
void main() {
  Future<List<DateSheetResult?>> open(
    WidgetTester tester,
    ScheduleDraft initial,
  ) {
    final zones = testZones();
    return openFrom<DateSheetResult>(
      tester,
      (context) => showDateSheet(
        context,
        initial: initial,
        clock: testClock(),
        zones: zones,
        pro: ValueNotifier(true),
        onOpenSettings: () {},
      ),
      size: const Size(420, 900),
    );
  }

  ScheduleDraft saved(List<DateSheetResult?> results) =>
      (results.single! as DateSheetSaved).draft;

  final timedNoDue = ScheduleDraft(
    date: DateSpec(start: d(2026, 12, 24, 16)),
    reminders: const ['TRIGGER:PT0S'],
  );

  Future<void> pickRow(WidgetTester tester, Pattern row, String name) async {
    final finder = find.bySemanticsLabel(row);
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
    await press(tester, name);
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();
  }

  testWidgets('§5.10 Q259 알림만 고르고 「날짜」 탭에서 저장하면 마감이 없다', (tester) async {
    final semantics = tester.ensureSemantics();
    final results = await open(tester, timedNoDue);
    await press(tester, '지속 시간');
    await pickRow(tester, RegExp('^알림 (?!지우기)'), '5분 일찍');
    await press(tester, '날짜');
    await press(tester, '저장');
    expect(saved(results).date, DateSpec(start: d(2026, 12, 24, 16)));
    expect(saved(results).reminders, hasLength(2));
    semantics.dispose();
  });

  testWidgets('§5.10 Q259 알림 지우기도 마감을 만들지 않는다', (tester) async {
    final semantics = tester.ensureSemantics();
    final results = await open(tester, timedNoDue);
    await press(tester, '지속 시간');
    await press(tester, '알림 지우기');
    await press(tester, '날짜');
    await press(tester, '저장');
    expect(saved(results).date, DateSpec(start: d(2026, 12, 24, 16)));
    expect(saved(results).reminders, isEmpty);
    semantics.dispose();
  });

  testWidgets('§5.10.4 Q259 「끝날 때」를 고르면 보이는 1시간을 마감으로 함께 저장한다', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final results = await open(tester, timedNoDue);
    await press(tester, '지속 시간');
    await pickRow(tester, RegExp('^알림 (?!지우기)'), '끝날 때');
    await press(tester, '날짜');
    await press(tester, '저장');
    expect(
      saved(results).date,
      DateSpec(start: d(2026, 12, 24, 16), due: d(2026, 12, 24, 17)),
    );
    semantics.dispose();
  });

  testWidgets('§4.5 Q259 탭에서 직접 정한 시작~끝은 알림을 골라도 남는다', (tester) async {
    final semantics = tester.ensureSemantics();
    final results = await open(
      tester,
      ScheduleDraft(date: DateSpec(start: d(2026, 12, 25), isAllDay: true)),
    );
    await press(tester, '지속 시간');
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await pickRow(tester, RegExp('^알림 (?!지우기)'), '5분 일찍');
    await press(tester, '날짜');
    await press(tester, '저장');
    expect(saved(results).date.due, isNotNull);
    semantics.dispose();
  });
}
