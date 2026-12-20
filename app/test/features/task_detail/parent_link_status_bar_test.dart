import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';

/// 부모 연결 화면의 머리(✕·✓)는 기기 위쪽 여백(안드로이드 상태 표시줄) 아래에 놓인다 (spec §5.5·F5 7, 4B-2 A31·A34 7장 8, 수정 회차 2 필수 수정 8).
/// 모달 시트 경로가 위쪽 여백을 지운 채로 자식에 넘기므로(`useSafeArea` 기본 false), 화면 전체 높이 갈래에서 ✕·✓ 가 상태 표시줄 밑으로 들어갔다.
/// 웹에는 상태 표시줄이 없어(위 여백 0) 드러나지 않는다 — 여기서 위 여백 50 을 흉내 낸다.
void main() {
  const statusBar = 50.0;

  for (final (name, size) in const [
    ('좁은 화면 전체 높이(411)', Size(411, 840)),
    ('넓은 화면 90% 높이(1400)', Size(1400, 900)),
  ]) {
    testWidgets('§5.5 A31 $name: 위 여백 50 일 때 ✕·✓ 의 위 끝이 그 아래에 있고 가운데 눌림이 닿는다', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final bed = await openDetailApp(tester, size: size);
      // 기기 위쪽 여백(상태 표시줄)을 흉내 낸다. 폭·높이는 그대로, 위 50 만 시스템이 쓴다.
      tester.view.padding = const FakeViewPadding(top: statusBar);
      tester.view.viewPadding = const FakeViewPadding(top: statusBar);
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.view.resetViewPadding);
      await settle(tester);

      await openRow(tester, '장보기');
      await tester.tap(semantics('상세 더보기'));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(semantics('부모 작업 연결'));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500));
      await settle(tester);

      for (final label in const ['부모 연결 닫기', '부모 연결 확인']) {
        final rect = tester.getRect(semantics(label));
        expect(
          rect.top,
          greaterThanOrEqualTo(statusBar),
          reason: '「$label」 위 끝이 상태 표시줄(위 여백 $statusBar) 아래여야 한다: $rect',
        );
        // 가운데를 눌러도 화면 위 여백 밖이다 (눌림이 상태 표시줄에 먹히지 않는다).
        expect(rect.center.dy, greaterThan(statusBar));
      }
      // 가운데를 눌러 ✕ 로 닫힌다.
      await tester.tapAt(tester.getCenter(semantics('부모 연결 닫기')));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500));
      expect(semantics('부모 연결 화면'), findsNothing);
      handle.dispose();
      await closeApp(tester, bed);
    });
  }
}
