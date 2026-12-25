import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/features/quick_date/korean_time_picker.dart';

import 'date_test_harness.dart';

void main() {
  Future<List<int?>> open(
    WidgetTester tester, {
    int initial = 16 * 60,
    Size size = const Size(420, 900),
  }) => openFrom<int>(
    tester,
    (context) => pickTimeOfDay(context, initialMinute: initial),
    size: size,
  );

  Future<void> confirm(WidgetTester tester) async {
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();
  }

  /// 시계판에서 12시 방향부터 [turn] 바퀴 돌아간 숫자 자리.
  Offset onDial(WidgetTester tester, double turn) {
    final center = tester.getCenter(find.byKey(const ValueKey('time-dial')));
    final angle = turn * 2 * math.pi;
    return center + Offset(math.sin(angle), -math.cos(angle)) * 104;
  }

  group('§4.5 시각 창 (12시간제, 캡처 33)', () {
    testWidgets('§4.5 처음 값은 「04 : 00 오후」, 그대로 확인하면 그 값', (tester) async {
      final semantics = tester.ensureSemantics();
      final results = await open(tester);
      expect(find.text('04'), findsOneWidget);
      expect(find.text('00'), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel('오후')),
        isSemantics(isSelected: true),
      );
      await confirm(tester);
      expect(results, [16 * 60]);
      semantics.dispose();
    });

    testWidgets('§4.5 시계판: 시를 누르면 분으로 넘어가고 오전으로 바꾼다', (tester) async {
      final semantics = tester.ensureSemantics();
      final results = await open(tester);
      await tester.tapAt(onDial(tester, 9 / 12));
      await tester.pumpAndSettle();
      await tester.tapAt(onDial(tester, 35 / 60));
      await tester.pumpAndSettle();
      await press(tester, '오전');
      await confirm(tester);
      expect(results, [9 * 60 + 35]);
      semantics.dispose();
    });

    testWidgets('§4.5 12는 오전이면 0시, 오후면 12시', (tester) async {
      final semantics = tester.ensureSemantics();
      var results = await open(tester);
      await tester.tapAt(onDial(tester, 0));
      await tester.pumpAndSettle();
      await confirm(tester);
      expect(results, [12 * 60]);
      results = await open(tester, initial: 30);
      expect(find.text('12'), findsOneWidget);
      expect(find.text('30'), findsOneWidget);
      await confirm(tester);
      expect(results, [30]);
      semantics.dispose();
    });

    testWidgets('§4.5 휠 입력(캡처 68)으로 바꾸고 시계판으로 돌아온다, 「취소」는 null', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      var results = await open(tester);
      await press(tester, '휠로 입력');
      expect(find.byKey(const ValueKey('time-dial')), findsNothing);
      tester.semantics.increase(find.semantics.byLabel('시'));
      await tester.pumpAndSettle();
      tester.semantics.decrease(find.semantics.byLabel('분'));
      await tester.pumpAndSettle();
      await press(tester, '시계판으로 입력');
      expect(find.text('05'), findsOneWidget);
      expect(find.text('59'), findsOneWidget);
      await confirm(tester);
      expect(results, [17 * 60 + 59]);
      results = await open(tester);
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      expect(results, [null]);
      semantics.dispose();
    });

    testWidgets('좁고 낮은 화면에서도 넘치지 않는다', (tester) async {
      final semantics = tester.ensureSemantics();
      for (final size in [...screenSizes, const Size(640, 360)]) {
        await open(tester, size: size);
        expect(tester.takeException(), isNull, reason: '$size');
        await press(tester, '휠로 입력');
        expect(tester.takeException(), isNull, reason: '$size');
        await tester.pumpWidget(const SizedBox());
      }
      semantics.dispose();
    });
  });
}
