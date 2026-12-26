import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/features/quick_date/date_sheet.dart';

import '../../support/app_harness.dart';
import '../../support/menu_steps.dart';
import '../../support/quick_add_steps.dart';
import '../../support/rows.dart';

/// 빠른 추가의 날짜 단추 → 달력 시트 → 새 할 일에 저장 (5A 계약 A23, spec §5.7·§5.6).
/// 시계는 2026-11-10(화) 09:00 UTC(서울 18:00), 기기 시간대는 서울.
void main() {
  Future<AppTestBed> openApp(
    WidgetTester tester, {
    Map<String, Object?>? settings,
    Size size = const Size(500, 900),
  }) async {
    final bed = await openMenuApp(
      tester,
      size: size,
      seed: (bed) {
        bed.readTimeZoneName = () async => 'Asia/Seoul';
        bed.harness.remote.tables['user_settings']!.add(
          tableRow(
            'user_settings',
            's1',
            changedAt: '2026-11-10T08:00:09.000000+00:00',
            extra: {
              'data': <String, Object?>{
                'smartListVisibility': {'today': 'show'},
                ...?settings,
              },
            },
          ),
        );
      },
    );
    await openQuickAdd(tester);
    return bed;
  }

  Future<void> tapOn(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(finder);
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
  }

  Finder inSheet(String name) => find.descendant(
    of: find.byType(DateSheet),
    matching: find.bySemanticsLabel(name),
  );

  Future<void> openSheet(WidgetTester tester) async {
    await tapOn(tester, semantics('날짜'));
    expect(find.byType(DateSheet), findsOneWidget);
  }

  Future<Map<String, Object?>> add(
    WidgetTester tester,
    AppTestBed bed, [
    String title = '새 일',
  ]) async {
    await typeAndSend(tester, title);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    return {...bed.harness.remote.insertedPayloads.last};
  }

  Future<void> close(WidgetTester tester, AppTestBed bed) async {
    await closeQuickAddWithEsc(tester);
    await tester.pump(const Duration(seconds: 1));
    await closeApp(tester, bed);
  }

  for (final (button, start, allDay) in const [
    ('오늘', '2026-11-10T00:00', true),
    ('내일', '2026-11-11T00:00', true),
    ('다음 월요일', '2026-11-16T00:00', true),
    ('오늘 저녁', '2026-11-10T17:00', false),
  ]) {
    testWidgets('§5.7 A23 「$button」 을 고르고 ✓ 하면 새 할 일의 시작은 $start', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final bed = await openApp(tester);
      await openSheet(tester);
      await tapOn(tester, inSheet(button));
      await tapOn(tester, inSheet('저장'));
      expect(find.byType(DateSheet), findsNothing);
      final row = await add(tester, bed);
      expect(row['start_local'], start);
      expect(row['is_all_day'], allDay);
      expect(row['time_zone'], 'Asia/Seoul');
      expect(row['repeat_rule'], isNull);
      await close(tester, bed);
      handle.dispose();
    });
  }

  testWidgets('§5.6 A23 「오늘 저녁」은 저녁 설정 시각이다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(
      tester,
      settings: {
        'smartTimes': {'evening': '19:30'},
      },
    );
    await openSheet(tester);
    await tapOn(tester, inSheet('오늘 저녁'));
    await tapOn(tester, inSheet('저장'));
    expect((await add(tester, bed))['start_local'], '2026-11-10T19:30');
    await close(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.9.3 A23 시트에서 「매주」도 정하면 새 할 일에 규칙·기준·다음 발생일이 저장된다', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester);
    await openSheet(tester);
    await tapOn(tester, inSheet('내일'));
    await tapOn(tester, find.bySemanticsLabel(RegExp('^반복 없음')));
    await tapOn(tester, find.bySemanticsLabel(RegExp(r'^매주 \(')));
    await tapOn(tester, inSheet('저장'));
    final row = await add(tester, bed);
    expect(row['start_local'], '2026-11-11T00:00');
    expect(row['repeat_rule'], contains('FREQ=WEEKLY'));
    expect(row['repeat_rule'], contains('BYDAY=WE'));
    expect(row['repeat_basis'], 'preset');
    expect(row['repeat_first_date'], '2026-11-11T00:00');
    expect(row['next_occurrence_at'], isNotNull);
    await close(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.7 A23 ✕ 는 고르던 것을 버리고, 저장한 뒤의 다음 할 일은 날짜 없이 시작한다', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester);
    await openSheet(tester);
    await tapOn(tester, inSheet('내일'));
    await tapOn(tester, inSheet('닫기'));
    expect((await add(tester, bed, '하나'))['start_local'], isNull);
    await openSheet(tester);
    await tapOn(tester, inSheet('내일'));
    await tapOn(tester, inSheet('저장'));
    expect((await add(tester, bed, '둘'))['start_local'], '2026-11-11T00:00');
    expect((await add(tester, bed, '셋'))['start_local'], isNull);
    await close(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.7 「오늘」 보기의 초기 날짜가 시트에 잡히고, 「날짜 삭제」하면 날짜 없이 만든다', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester, size: const Size(1000, 900));
    await closeQuickAddWithEsc(tester);
    await tester.tap(menuLine('오늘'));
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    await openQuickAdd(tester);
    await openSheet(tester);
    await tapOn(tester, inSheet('날짜 삭제'));
    final row = await add(tester, bed);
    expect(row['start_local'], isNull);
    expect(row['is_all_day'], isNot(true));
    await close(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.7 F2 4 닫았다 다시 열면 고른 날짜·반복이 글과 함께 돌아온다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester);
    await quickAddText(tester, '회의');
    await openSheet(tester);
    await tapOn(tester, inSheet('내일'));
    await tapOn(tester, find.bySemanticsLabel(RegExp('^반복 없음')));
    await tapOn(tester, find.bySemanticsLabel(RegExp(r'^매주 \(')));
    await tapOn(tester, inSheet('저장'));
    await closeQuickAddWithEsc(tester);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    expect(quickAddField, findsNothing);
    await openQuickAdd(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('회의'), findsOneWidget);
    await sendQuickAdd(tester);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    final row = bed.harness.remote.insertedPayloads.last;
    expect(row['title'], '회의');
    expect(row['start_local'], '2026-11-11T00:00');
    expect(row['repeat_rule'], contains('FREQ=WEEKLY'));
    // 저장하면 보관을 비운다: 다시 열어 만든 것은 날짜가 없다.
    await closeQuickAddWithEsc(tester);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    await openQuickAdd(tester);
    await tester.pump(const Duration(seconds: 1));
    expect((await add(tester, bed, '다음'))['start_local'], isNull);
    await close(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.7 날짜를 골라 저장한 뒤 열린 창의 날짜 단추 색이 돌아온다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester);
    Color? iconColor() => tester
        .widget<Icon>(
          find.descendant(
            of: find.byType(IconButton),
            matching: find.byIcon(Icons.calendar_today_outlined),
          ),
        )
        .color;
    await openSheet(tester);
    await tapOn(tester, inSheet('내일'));
    await tapOn(tester, inSheet('저장'));
    expect(iconColor(), isNotNull);
    await add(tester, bed);
    expect(quickAddField, findsOneWidget);
    expect(iconColor(), isNull);
    await close(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.7 F2 4 글 없이 날짜만 고르고 닫으면 버린다 (사람 결정)', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester);
    await openSheet(tester);
    await tapOn(tester, inSheet('내일'));
    await tapOn(tester, inSheet('저장'));
    await closeQuickAddWithEsc(tester);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    await openQuickAdd(tester);
    await tester.pump(const Duration(seconds: 1));
    expect((await add(tester, bed))['start_local'], isNull);
    await close(tester, bed);
    handle.dispose();
  });
}
