import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/menu_steps.dart';
import '../../support/sync_harness.dart';

/// 메뉴 줄 글자 크기 (4A-1 평가자 권장 수정 2, 4A-2 계약 A62): 4A-1 3회차 측정으로 우리 글자가 원본보다 약 15~25% 컸다
/// (「기본함」 폭 58 vs 49, 「Personal」 90 vs 71 — 반 크기 그림). 줄 높이·아이콘·개수 글자·글자 시작 x 는 그대로다.
void main() {
  /// 같은 글꼴·굵기로 16sp(수정 전 글자 크기)일 때의 글자 폭.
  double widthAt16(String text, TextStyle style) {
    final painter = TextPainter(text: TextSpan(text: text, style: style.copyWith(fontSize: 16)), textDirection: TextDirection.ltr)..layout();
    return painter.width;
  }

  testWidgets('§5.11.12 4A-2 A62 메뉴 줄 글자 폭이 수정 전(16sp)의 0.789~0.845 배다 — 원본 대비 0.92~1.08 이 되는 범위(49/58·71/90)', (tester) async {
    final bed = await openMenuApp(tester, seed: (bed) {
      bed.harness.remote.tables['lists']!.add(listRow('l-personal', 'Personal', sortOrder: 1));
    });

    for (final name in ['기본함', 'Personal']) {
      final text = tester.widget<Text>(menuLine(name));
      final style = DefaultTextStyle.of(tester.element(menuLine(name))).style.merge(text.style);
      final paragraph = tester.renderObject<RenderParagraph>(menuLine(name));
      final ratio = paragraph.getMaxIntrinsicWidth(double.infinity) / widthAt16(name, style);
      expect(ratio, inInclusiveRange(0.789, 0.845), reason: '$name 폭 / 16sp 폭');
    }
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.12 4A-2 A62 글자만 줄고 줄 높이(46)·아이콘 크기(24)·개수 글자 크기(15)·글자 시작 x 는 그대로다', (tester) async {
    final bed = await openMenuApp(tester, seed: (bed) {
      bed.harness.remote.tables['lists']!.add(listRow('l-personal', 'Personal', sortOrder: 1));
      bed.harness.remote.addTask(taskIn('i1', SyncHarness.inboxId, title: 'Workout'));
    });

    final inkWell = find.ancestor(of: menuLine('기본함'), matching: find.byType(InkWell)).first;
    expect(tester.getSize(inkWell).height, 46, reason: '아이콘 24 + 위아래 여백 11 + 11');
    final icon = tester.widget<Icon>(find.descendant(of: inkWell, matching: find.byType(Icon)).first);
    expect(icon.size, 24);
    // 글자 시작 x = 줄 왼쪽 + 가로 여백 16 + 아이콘 24 + 간격 8 (4A-1 에서 맞춘 위치).
    final lineLeft = tester.getTopLeft(inkWell).dx;
    expect(tester.getTopLeft(menuLine('기본함')).dx - lineLeft, 16 + 24 + 8);
    final count = tester.widgetList<Text>(find.descendant(of: inkWell, matching: find.byType(Text))).where((t) => t.data == '1').single;
    expect(count.style!.fontSize, 15);
    await closeApp(tester, bed);
  });
}
