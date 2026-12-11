import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/layout.dart';

import '../../support/app_harness.dart';
import '../../support/menu_steps.dart';

/// 목록 화면 제목 줄의 ⋮ 위치 (4A-2 검수 1회차 필수 수정 3, A55): 원본 `03-inbox` 캡처에서 ⋮ 는 목록 칸의 오른쪽 끝(411dp 폭에서 가운데 ≈385dp)이다.
void main() {
  testWidgets(
    '§5.11.9 A55 폭 411: ⋮ 가운데가 오른쪽 가장자리에서 약 25dp (≈385dp)이고 제목 줄 오른쪽 끝에 붙는다',
    (tester) async {
      final bed = await openMenuApp(tester, size: const Size(411, 840));
      final center = tester.getCenter(find.byIcon(Icons.more_vert));
      expect(
        center.dx,
        closeTo(385, 3),
        reason: '원본 캡처 ≈385dp (이전 코드는 제목 뒤 빈 칸 때문에 ≈290dp)',
      );
      expect(
        tester.getRect(find.byIcon(Icons.more_vert)).right,
        lessThanOrEqualTo(411),
      );
      await closeApp(tester, bed);
    },
  );

  testWidgets('§5.11.9 A55 폭 1280: ⋮ 가 목록 칸(최대 폭)의 오른쪽 끝에 있다', (tester) async {
    final bed = await openMenuApp(tester, size: const Size(1280, 800));
    final column = find.byWidgetPredicate(
      (w) =>
          w is ConstrainedBox &&
          w.constraints.maxWidth == listBodyMaxWidth &&
          w.constraints.minWidth == 0,
    );
    final columnRight = tester.getRect(column.first).right;
    final iconRight = tester.getRect(find.byIcon(Icons.more_vert)).right;
    expect(columnRight - iconRight, lessThan(16), reason: '⋮ 오른쪽에 큰 빈 칸이 없다');
    await closeApp(tester, bed);
  });
}
