import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';

/// 상세의 입력 막대(태그·체크리스트·📎)는 기기 아래쪽 여백(안드로이드 내비게이션 바) 위에 놓인다 (spec §2 S7·§5.8, ITEM-154, 4B-3 A38 (1)).
/// 모달 시트 경로는 아래 시트를 창의 아래 끝까지 붙여서, 창 전체를 쓰는(edge-to-edge) 안드로이드에서 막대가 바 밑으로 들어갔다.
/// 웹에는 내비게이션 바가 없어(아래 여백 0) 드러나지 않는다. 여기서 아래 여백 48 을 흉내 낸다.
void main() {
  const navBar = 48.0;
  const keyboard = 300.0;
  const size = Size(411, 840);
  const barNames = ['태그 입력', '체크리스트로 변환', '첨부 추가'];

  Future<AppTestBed> open(WidgetTester tester, {required bool full}) async {
    final bed = await openDetailApp(tester, size: size);
    tester.view.padding = const FakeViewPadding(bottom: navBar);
    tester.view.viewPadding = const FakeViewPadding(bottom: navBar);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    addTearDown(tester.view.resetViewInsets);
    await settle(tester);
    await openRow(tester, '장보기');
    if (full) {
      await tester.drag(
        find.byKey(const Key('detail-drag-strip')),
        const Offset(0, -300),
      );
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500));
      await settle(tester);
    }
    return bed;
  }

  /// 자판이 뜬다. 실제 기기는 그동안 `padding.bottom` 이 0 이고 `viewPadding.bottom` 은 그대로다 (가짜 뷰는 이 계산을 대신하지 않는다).
  Future<void> raiseKeyboard(WidgetTester tester) async {
    tester.view.viewInsets = const FakeViewPadding(bottom: keyboard);
    tester.view.padding = FakeViewPadding.zero;
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
  }

  for (final (name, full) in const [('시트 모양', false), ('전체 화면', true)]) {
    testWidgets('§5.8 A38 $name: 아래 여백 48 일 때 입력 막대의 단추가 그 위에 있고 눌린다', (
      tester,
    ) async {
      final bed = await open(tester, full: full);
      for (final label in barNames) {
        final rect = tester.getRect(semantics(label));
        expect(
          rect.bottom,
          closeTo(size.height - navBar, 0.5),
          reason: '「$label」 아래 끝이 내비게이션 바 위 끝에 닿는다: $rect',
        );
      }
      // 흰 바탕은 바 밑(창 아래 끝)까지 이어진다.
      expect(
        tester.getRect(find.byType(AnimatedContainer).last).bottom,
        size.height,
      );
      await tester.tapAt(tester.getCenter(semantics('첨부 추가')));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500));
      expect(semantics('파일'), findsOneWidget);
      await closeApp(tester, bed);
    });

    testWidgets('§5.8 A38 $name: 자판이 뜨면 막대는 자판 바로 위다 (아래 여백이 두 번 더해지지 않는다)', (
      tester,
    ) async {
      final bed = await open(tester, full: full);
      await raiseKeyboard(tester);
      for (final label in barNames) {
        expect(
          tester.getRect(semantics(label)).bottom,
          closeTo(size.height - keyboard, 0.5),
          reason: '「$label」',
        );
      }
      await closeApp(tester, bed);
    });

    testWidgets('§5.8 A38 $name: 태그 입력 칸으로 바뀐 막대도 아래 여백 위에 있다', (tester) async {
      final bed = await open(tester, full: full);
      await tester.tap(semantics('태그 입력'));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        tester.getRect(semantics('태그 입력')).bottom,
        lessThanOrEqualTo(size.height - navBar + 0.5),
      );
      await closeApp(tester, bed);
    });
  }
}
