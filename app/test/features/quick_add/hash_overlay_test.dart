import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/quick_add/draft.dart';
import 'package:todo_app/features/quick_add/quick_add.dart';

import '../../support/app_harness.dart';
import '../../support/quick_add_host.dart';
import '../../support/quick_add_steps.dart';

/// 「#」 후보 카드가 입력 시트 위로 겹쳐 뜬다 (spec §5.7 [추정], 원본 캡처 10b, 4B-3 A43 단계 1, Q127 (3), H-a (가)).
/// 값은 계약·캡처 쪽에서 가져온다: 카드 왼쪽 52dp, 폭 196dp, 최대 높이 132dp, 카드 아래 끝이 시트 위 끝.
void main() {
  final card = find.byKey(const Key('quick-add-tag-candidates'));
  final surface = find.byKey(quickAddSurfaceKey);

  Future<void> typeText(WidgetTester tester, String text) async {
    await tester.enterText(quickAddField, text);
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 50));
    await settle(tester);
  }

  Rect fieldRect(WidgetTester tester) => tester.getRect(quickAddField);
  Rect toolRect(WidgetTester tester) => tester.getRect(semantics('빠른 추가 태그'));

  void expectRectClose(Rect actual, Rect expected, String what) {
    expect(
      (actual.left - expected.left).abs(),
      lessThanOrEqualTo(1),
      reason: '$what left',
    );
    expect(
      (actual.top - expected.top).abs(),
      lessThanOrEqualTo(1),
      reason: '$what top',
    );
    expect(
      (actual.width - expected.width).abs(),
      lessThanOrEqualTo(1),
      reason: '$what width',
    );
    expect(
      (actual.height - expected.height).abs(),
      lessThanOrEqualTo(1),
      reason: '$what height',
    );
  }

  for (final (name, size) in const [
    ('아래 시트(411)', Size(411, 840)),
    ('가운데 대화상자(1280)', Size(1280, 900)),
  ]) {
    group('§5.7 A43 「#」 후보 카드 겹침 $name', () {
      testWidgets('§5.7 A43 카드는 시트 밖 바로 위에 뜬다: 아래 끝 = 시트 위 끝, 왼쪽 52, 폭 196', (
        tester,
      ) async {
        await openQuickAddHost(tester, size: size);
        await typeText(tester, '장보기 #');

        expect(card, findsOneWidget);
        final c = tester.getRect(card);
        final s = tester.getRect(surface);
        expect(c.bottom, closeTo(s.top, 1), reason: '카드 아래 끝이 시트 위 끝');
        expect(c.top, lessThan(s.top), reason: '시트 안이 아니라 위로 겹친다');
        expect(c.left - s.left, closeTo(52, 1));
        expect(c.width, closeTo(196, 1));
        await closeQuickAddHost(tester);
      });

      testWidgets('§5.7 A43 후보 줄의 가운데를 실제로 눌러 고른다 (겹친 카드도 눌린다, Q127)', (
        tester,
      ) async {
        await openQuickAddHost(tester, size: size);
        await typeText(tester, '장보기 #');
        for (final tag in ['home', 'work', '업무']) {
          expect(find.text('#$tag'), findsOneWidget);
        }

        await tester.tapAt(tester.getCenter(find.text('#work')));
        await settle(tester);

        expect(
          tester.widget<TextField>(quickAddField).controller!.text,
          '장보기 #work ',
        );
        expect(card, findsNothing, reason: '골랐으니 카드가 닫힌다');
        await closeQuickAddHost(tester);
      });

      testWidgets('§5.7 A43 카드 안 여백(줄 사이·위아래 패딩)을 눌러도 창이 닫히지 않는다', (
        tester,
      ) async {
        final host = await openQuickAddHost(tester, size: size);
        await typeText(tester, '장보기 #');
        final c = tester.getRect(card);

        await tester.tapAt(Offset(c.center.dx, c.top + 4));
        await settle(tester);
        await tester.tapAt(Offset(c.right - 4, c.center.dy));
        await settle(tester);

        expect(host.closed, isFalse);
        expect(card, findsOneWidget);
        await closeQuickAddHost(tester);
      });

      testWidgets('§5.7 A43 카드가 떠도 시트·칸·「#」 단추의 자리와 크기가 그대로다 (±1px)', (
        tester,
      ) async {
        await openQuickAddHost(tester, size: size);
        await typeText(tester, '장보기');
        expect(card, findsNothing);
        final surface0 = tester.getRect(surface);
        final field0 = fieldRect(tester);
        final tool0 = toolRect(tester);

        await typeText(tester, '장보기 #');
        expect(card, findsOneWidget);
        expectRectClose(tester.getRect(surface), surface0, '시트');
        expectRectClose(fieldRect(tester), field0, '칸');
        expectRectClose(toolRect(tester), tool0, '도구 줄');

        await typeText(tester, '장보기');
        expect(card, findsNothing);
        expectRectClose(tester.getRect(surface), surface0, '카드 닫힌 뒤 시트');
        expectRectClose(fieldRect(tester), field0, '카드 닫힌 뒤 칸');
        await closeQuickAddHost(tester);
      });

      testWidgets('§5.7 A43 태그 10개면 카드 높이는 132 에서 멈추고 안에서 스크롤한다', (
        tester,
      ) async {
        await openQuickAddHost(
          tester,
          size: size,
          tags: [for (var i = 0; i < 10; i++) 'tag$i'],
        );
        await typeText(tester, '장보기 #');

        expect(tester.getRect(card).height, closeTo(132, 1));
        expect(find.byType(Scrollable), findsWidgets);
        await closeQuickAddHost(tester);
      });

      testWidgets('§5.7 A43 후보가 하나뿐이면 카드는 한 줄 높이(40 + 위아래 패딩 20)다', (
        tester,
      ) async {
        await openQuickAddHost(tester, size: size);
        await typeText(tester, '장보기 #ho');

        expect(find.text('#home'), findsOneWidget);
        expect(tester.getRect(card).height, closeTo(60, 1));
        await closeQuickAddHost(tester);
      });

      testWidgets('§5.7 A43 Esc 는 창을 닫고 카드도 같이 사라진다', (tester) async {
        final host = await openQuickAddHost(tester, size: size);
        await typeText(tester, '장보기 #');

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);
        await tester.pump(const Duration(milliseconds: 500));

        expect(host.closed, isTrue);
        expect(card, findsNothing);
        await closeQuickAddHost(tester);
      });
    });
  }

  group('§5.7 A43 「#」 후보 카드 겹침 아래 시트(411) 바깥 누름', () {
    testWidgets('§5.7 A43 카드 위쪽 투명한 곳을 누르면 시트가 닫히고 입력은 보관된다', (tester) async {
      final host = await openQuickAddHost(tester, size: const Size(411, 840));
      await typeText(tester, '장보기 #');
      final s = tester.getRect(surface);

      await tester.tapAt(Offset(380, s.top - 120));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500));

      expect(host.closed, isTrue);
      expect(host.drafts.restore(_general), '장보기 #');
      await closeQuickAddHost(tester);
    });

    testWidgets('§5.7 A43 카드 옆(왼쪽 52 바깥) 투명한 곳도 닫는다', (tester) async {
      final host = await openQuickAddHost(tester, size: const Size(411, 840));
      await typeText(tester, '장보기 #');
      final c = tester.getRect(card);

      await tester.tapAt(Offset(20, c.center.dy));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500));

      expect(host.closed, isTrue);
      await closeQuickAddHost(tester);
    });

    testWidgets('§5.7 A43 키보드가 올라와 있어도(높이 300) 카드는 시트 위에 붙고 시트가 키보드 위에 있다', (
      tester,
    ) async {
      await openQuickAddHost(
        tester,
        size: const Size(411, 840),
        keyboardHeight: 300,
      );
      await typeText(tester, '장보기 #');

      final s = tester.getRect(surface);
      final c = tester.getRect(card);
      expect(s.bottom, closeTo(840 - 300, 1));
      expect(c.bottom, closeTo(s.top, 1));
      await closeQuickAddHost(tester);
    });

    testWidgets('§5.7 A43 키가 낮은 화면(키보드 660)에서 카드 자리가 모자라면 카드를 그리지 않는다', (
      tester,
    ) async {
      await openQuickAddHost(
        tester,
        size: const Size(411, 840),
        keyboardHeight: 660,
      );
      await typeText(tester, '장보기 #');

      final s = tester.getRect(surface);
      expect(s.top, lessThan(40), reason: '남는 자리 40 미만');
      expect(card, findsNothing, reason: '카드 자리(<40)가 없다');
      await closeQuickAddHost(tester);
    });
  });

  group('§5.7 A43 「#」 후보 카드 겹침 가운데 대화상자 바깥 누름·낮은 화면', () {
    testWidgets('§5.7 A43 대화상자 위치·크기는 카드가 떠도 ±1px 그대로다 (세 번 잰다)', (
      tester,
    ) async {
      await openQuickAddHost(tester, size: const Size(1280, 900));
      await typeText(tester, '장보기');
      final before = tester.getRect(surface);

      for (var i = 0; i < 3; i++) {
        await typeText(tester, '장보기 #');
        expectRectClose(tester.getRect(surface), before, '카드 열림 $i');
        await typeText(tester, '장보기');
        expectRectClose(tester.getRect(surface), before, '카드 닫힘 $i');
      }
      await closeQuickAddHost(tester);
    });

    testWidgets('§5.7 A43 어두운 바깥(8,8)을 누르면 닫히고 입력은 보관된다', (tester) async {
      final host = await openQuickAddHost(tester, size: const Size(1280, 900));
      await typeText(tester, '장보기 #');

      await tester.tapAt(const Offset(8, 8));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500));

      expect(host.closed, isTrue);
      expect(host.drafts.restore(_general), '장보기 #');
      await closeQuickAddHost(tester);
    });

    testWidgets('§5.7 A43 키가 낮은 화면(높이 260): 카드는 대화상자 위의 남는 자리 안에서만 그린다', (
      tester,
    ) async {
      await openQuickAddHost(tester, size: const Size(1280, 260));
      await typeText(tester, '장보기 #');
      final s = tester.getRect(surface);
      final room = s.top - 8;

      expect(room, greaterThanOrEqualTo(40), reason: '이 크기에서는 카드 자리가 남는다');
      final c = tester.getRect(card);
      expect(c.top, greaterThanOrEqualTo(0));
      expect(c.bottom, closeTo(s.top, 1));
      expect(
        c.height,
        lessThanOrEqualTo(room + 1),
        reason: '남는 자리보다 크지 않다(안에서 스크롤)',
      );
      expect(c.height, lessThan(132), reason: '자리가 모자라 최대 높이보다 낮아진다');
      await closeQuickAddHost(tester);
    });

    testWidgets('§5.7 A43 키가 아주 낮은 화면(높이 200)에서는 카드를 그리지 않고 칸은 그대로 쓴다', (
      tester,
    ) async {
      await openQuickAddHost(tester, size: const Size(1280, 200));
      await typeText(tester, '장보기 #');

      final s = tester.getRect(surface);
      expect(s.top - 8, lessThan(40), reason: '이 크기에서는 카드 자리가 없다');
      expect(card, findsNothing);
      expect(tester.widget<TextField>(quickAddField).controller!.text, '장보기 #');
      await closeQuickAddHost(tester);
    });
  });
}

const _general = QuickAddDraftKey.general;
