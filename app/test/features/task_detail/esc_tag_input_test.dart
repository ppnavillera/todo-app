import 'package:flutter/widgets.dart' show Key, Size;
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';

/// 태그 입력 칸이 떠 있을 때 Esc 는 칸만 먼저 닫고, 다음 Esc 가 상세를 닫는다 (B §4.4 Esc, 4B-1 평가 권장 3, 사람 결정 5, 4B-2 A8).
/// 세 틀(아래 시트·가운데 팝업·오른쪽 패널) 모두 같다.
void main() {
  final tagBox = find.byKey(const Key('tag-field-box'));
  for (final (frame, size) in const [
    ('아래 시트(500)', Size(500, 900)),
    ('가운데 팝업(900)', Size(900, 900)),
    ('오른쪽 패널(1400)', Size(1400, 900)),
  ]) {
    testWidgets(
      'B §4.4 $frame: 태그 입력 칸이 떠 있을 때 Esc 는 칸만 닫고 상세는 남고, 다음 Esc 가 상세를 닫는다',
      (tester) async {
        final bed = await openDetailApp(tester, size: size);
        await openRow(tester, '장보기');
        expect(detailRoot, findsOneWidget);

        await tester.tap(semantics('태그 입력'));
        await settle(tester);
        expect(tagBox, findsOneWidget, reason: '태그 입력 칸이 열렸다');

        await pressEscape(tester);
        expect(tagBox, findsNothing, reason: '첫 Esc 는 칸만 닫는다');
        expect(detailRoot, findsOneWidget, reason: '상세는 남는다');

        await pressEscape(tester);
        expect(detailRoot, findsNothing, reason: '다음 Esc 가 상세를 닫는다');
        await closeApp(tester, bed);
      },
    );
  }
}
