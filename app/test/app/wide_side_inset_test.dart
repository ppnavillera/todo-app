import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_harness.dart';
import '../support/detail_steps.dart';

/// 가로 화면의 옆 여백(카메라 구멍·둥근 모서리)은 그 끝에 닿은 단만 한 번 비운다 (B-flutter §4.4, 4B-3 검수 2회차 필수 수정 6).
/// 왼쪽 메뉴가 이미 구멍을 피했는데 목록 단이 같은 폭을 또 비워 카드가 안쪽으로 밀렸다.
void main() {
  const size = Size(1200, 540);
  const hole = 48.0;
  const statusBar = 24.0;
  final listColumn = find.byKey(const Key('list-column'));

  /// 화면을 열고 [left]·[right] 여백을 준다.
  Future<AppTestBed> open(
    WidgetTester tester, {
    double left = 0,
    double right = 0,
  }) async {
    final bed = await openDetailApp(tester, size: size);
    final padding = FakeViewPadding(left: left, right: right, top: statusBar);
    tester.view.padding = padding;
    tester.view.viewPadding = padding;
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
    return bed;
  }

  /// 목록 단 안에서 첫 행의 왼쪽·오른쪽 빈 폭과 위 자리.
  ({double left, double right, double top}) rowGaps(WidgetTester tester) {
    final column = tester.getRect(listColumn);
    final row = tester.getRect(semantics('장보기 열기'));
    return (
      left: row.left - column.left,
      right: column.right - row.right,
      top: row.top,
    );
  }

  Future<({double left, double right, double top})> baseline(
    WidgetTester tester, {
    required bool panel,
  }) async {
    final bed = await open(tester);
    if (panel) {
      await openRow(tester, '장보기');
    }
    final gaps = rowGaps(tester);
    await closeApp(tester, bed);
    return gaps;
  }

  testWidgets('§4.4 왼쪽 여백 48: 메뉴만 비키고 목록 행의 자리는 여백이 없을 때와 같다', (tester) async {
    final plain = await baseline(tester, panel: false);
    final bed = await open(tester, left: hole);
    final menuText = tester.getRect(find.text('기본함').first);
    expect(menuText.left, greaterThanOrEqualTo(hole), reason: '메뉴 글은 구멍을 피한다');
    final gaps = rowGaps(tester);
    expect(gaps.left, closeTo(plain.left, 0.5), reason: '목록 왼쪽 여백은 한 번만');
    expect(gaps.right, closeTo(plain.right, 0.5));
    expect(gaps.top, closeTo(plain.top, 0.5), reason: '위 여백은 다시 생기지 않는다');
    await closeApp(tester, bed);
  });

  testWidgets('§4.4 오른쪽 여백 48: 패널이 없으면 목록이, 있으면 패널이 비킨다', (tester) async {
    final plain = await baseline(tester, panel: true);
    final bed = await open(tester, right: hole);
    expect(
      tester.getRect(semantics('장보기 열기')).right,
      lessThanOrEqualTo(size.width - hole + 0.5),
      reason: '패널이 없으면 목록이 오른쪽 끝이다',
    );
    await openRow(tester, '장보기');
    expect(
      tester.getRect(semantics('상세 더보기')).right,
      lessThanOrEqualTo(size.width - hole + 0.5),
      reason: '패널이 비킨다',
    );
    final gaps = rowGaps(tester);
    expect(gaps.left, closeTo(plain.left, 0.5));
    expect(gaps.right, closeTo(plain.right, 0.5), reason: '가운데 단은 비우지 않는다');
    await closeApp(tester, bed);
  });
}
