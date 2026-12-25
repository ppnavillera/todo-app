import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/quick_date/quick_date.dart';
import 'package:todo_app/core/rules/quick_date/quick_date_popup.dart';
import 'package:todo_app/features/quick_date/line_icons.dart';
import 'package:todo_app/features/quick_date/quick_date_popup.dart';

import 'date_test_harness.dart';

void main() {
  late List<QuickDateMode> modes;

  setUp(() => modes = []);

  Future<List<QuickDateChoice?>> open(
    WidgetTester tester, {
    DateSpec current = const DateSpec(),
    QuickDateMode mode = QuickDateMode.basic,
    bool canSkip = false,
    Size size = const Size(420, 900),
  }) {
    final zones = testZones();
    return openFrom<QuickDateChoice>(
      tester,
      (context) => showQuickDatePopup(
        context,
        current: current,
        mode: mode,
        canSkip: canSkip,
        clock: testClock(),
        zones: zones,
        onModeChanged: modes.add,
      ),
      size: size,
    );
  }

  Future<void> expectEnabled(
    WidgetTester tester,
    String label,
    bool enabled,
  ) async => expect(
    tester.getSemantics(find.bySemanticsLabel(label)),
    isSemantics(isButton: true, hasEnabledState: true, isEnabled: enabled),
    reason: label,
  );

  group('§5.6 빠른 지정 팝업', () {
    testWidgets('§5.6 기본 6칸과 전환 단추, 길게 누르기 안내 글은 없다', (tester) async {
      final semantics = tester.ensureSemantics();
      await open(tester);
      for (final label in [
        '오늘',
        '내일',
        '다음 월요일',
        '날짜 선택',
        '반복 건너뛰기',
        '삭제',
        '고급 모드로 전환하기',
      ]) {
        expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
      }
      expect(find.textContaining('길게'), findsNothing);
      await expectEnabled(tester, '반복 건너뛰기', false);
      await expectEnabled(tester, '삭제', false);
      await expectEnabled(tester, '내일', true);
      semantics.dispose();
    });

    testWidgets('§5.6 「내일」은 그 값을 돌려주고 닫힌다', (tester) async {
      final semantics = tester.ensureSemantics();
      final results = await open(tester);
      await press(tester, '내일');
      expect(
        (results.single! as QuickDateApply).date,
        DateSpec(start: d(2026, 12, 25), isAllDay: true),
      );
      expect(find.text('내일'), findsNothing);
      semantics.dispose();
    });

    testWidgets('§5.6 값이 지금과 같으면 null, 흐린 칸은 눌러도 닫히지 않는다', (tester) async {
      final semantics = tester.ensureSemantics();
      final results = await open(
        tester,
        current: DateSpec(start: d(2026, 12, 24), isAllDay: true),
      );
      await tester.tap(find.text('반복 건너뛰기'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(results, isEmpty);
      await press(tester, '오늘');
      expect(results, [null]);
      semantics.dispose();
    });

    testWidgets('§5.6 날짜 선택·건너뛰기·삭제는 뜻만 돌려준다', (tester) async {
      final semantics = tester.ensureSemantics();
      final current = DateSpec(start: d(2026, 12, 30), isAllDay: true);
      for (final (label, type) in [
        ('날짜 선택', isA<QuickDateOpenCalendar>()),
        ('반복 건너뛰기', isA<QuickDateSkipRepeat>()),
        ('삭제', isA<QuickDateClear>()),
      ]) {
        final results = await open(tester, current: current, canSkip: true);
        await press(tester, label);
        expect(results.single, type, reason: label);
      }
      semantics.dispose();
    });

    testWidgets('§5.6 모드를 바꿔도 닫히지 않고, 고급은 12칸·종일은 상대 시간이 흐리다', (tester) async {
      final semantics = tester.ensureSemantics();
      final results = await open(
        tester,
        current: DateSpec(start: d(2026, 12, 24), isAllDay: true),
      );
      await press(tester, '고급 모드로 전환하기');
      expect(modes, [QuickDateMode.advanced]);
      expect(results, isEmpty);
      for (final label in ['시각 없음', '09:00', '13:00', '17:00']) {
        await expectEnabled(tester, label, true);
      }
      for (final m in ['10', '60', '180', '1440']) {
        await expectEnabled(tester, '+$m분', false);
        await expectEnabled(tester, '−$m분', false);
      }
      await press(tester, '기본 모드로 전환하기');
      expect(modes, [QuickDateMode.advanced, QuickDateMode.basic]);
      expect(find.bySemanticsLabel('날짜 선택'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('§5.6 고급: 「+60분」', (tester) async {
      final semantics = tester.ensureSemantics();
      final results = await open(
        tester,
        current: DateSpec(start: d(2026, 12, 24, 9)),
        mode: QuickDateMode.advanced,
      );
      await press(tester, '+60분');
      expect(
        (results.single! as QuickDateApply).date.start,
        d(2026, 12, 24, 10),
      );
      semantics.dispose();
    });

    testWidgets('§5.6 고급 12칸은 3열 4줄이다 (5A 계약 0.5)', (tester) async {
      await open(tester, mode: QuickDateMode.advanced);
      final icons = find.byType(LineIcon);
      expect(icons, findsNWidgets(12));
      final places = [
        for (var i = 0; i < 12; i++) tester.getCenter(icons.at(i)),
      ];
      expect({for (final o in places) o.dx}.length, 3);
      expect({for (final o in places) o.dy}.length, 4);
    });

    testWidgets('세 폭(360·800·1280)에서 고급 12칸이 넘치지 않는다', (tester) async {
      for (final size in screenSizes) {
        await open(tester, mode: QuickDateMode.advanced, size: size);
        expect(tester.takeException(), isNull, reason: '$size');
        await tester.pumpWidget(const SizedBox());
      }
    });
  });
}
