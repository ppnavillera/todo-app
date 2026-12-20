import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/menu_steps.dart';

/// 부모 연결 화면의 후보 줄 크기 (spec §5.5 「부모 연결」, 원본 캡처 `22` ÷2.625, 4B-3 A18 다섯 값, 4B-2 평가 권장 (b)).
/// 허용 범위는 캡처 쪽 숫자(px)를 2.625 로 나눈 것이다. 구현이 쓰는 값을 거꾸로 적지 않는다.
void main() {
  const dpr = 2.625;

  Future<AppTestBed> openParentScreen(WidgetTester tester, Size size) async {
    final bed = await openDetailApp(
      tester,
      size: size,
      seed: (b) {
        b.harness.remote
          ..addList(listRow('l-work', '업무', sortOrder: 1))
          ..addTask(taskIn('p1', 'l-work', title: 'Report', sortOrder: 1))
          ..addTask(taskIn('p2', 'l-work', title: 'Research', sortOrder: 2))
          ..addTask(taskIn('p3', 'l-work', title: 'Workout', sortOrder: 3));
      },
    );
    await openRow(tester, '장보기');
    for (final label in ['상세 더보기', '부모 작업 연결']) {
      await tester.tap(semantics(label));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500));
      await settle(tester);
    }
    return bed;
  }

  Finder candidate(String title) => semantics('부모 후보 $title');

  for (final (name, size) in const [
    ('폭 411', Size(411, 840)),
    ('폭 1400', Size(1400, 900)),
  ]) {
    group('§5.5 A18 부모 연결 후보 줄 $name', () {
      testWidgets('§5.5 A18 ① 줄 높이(줄 사이 간격)는 캡처 22 의 165~176px ÷ 2.625 안이다', (
        tester,
      ) async {
        final bed = await openParentScreen(tester, size);
        final first = tester.getRect(candidate('Report'));
        final second = tester.getRect(candidate('Research'));
        final pitch = second.top - first.top;

        expect(pitch, greaterThanOrEqualTo(165 / dpr));
        expect(pitch, lessThanOrEqualTo(176 / dpr));
        expect(first.height, closeTo(pitch, 0.5), reason: '줄 사이에 틈이 없다');
        await closeApp(tester, bed);
      });

      testWidgets('§5.5 A18 ② 둥근 선택 표시 지름은 캡처 22 의 46px ±4 ÷ 2.625 안이다', (
        tester,
      ) async {
        final bed = await openParentScreen(tester, size);
        final circle = find.descendant(
          of: candidate('Report'),
          matching: find.byWidgetPredicate(
            (w) =>
                w is Container &&
                w.decoration is BoxDecoration &&
                (w.decoration! as BoxDecoration).shape == BoxShape.circle,
          ),
        );
        final d = tester.getSize(circle).width;

        expect(d, greaterThanOrEqualTo(42 / dpr));
        expect(d, lessThanOrEqualTo(50 / dpr));
        expect(tester.getSize(circle).height, d, reason: '원');
        await closeApp(tester, bed);
      });

      testWidgets('§5.5 A18 ③ 제목 글자 크기는 이전(17)보다 약 15% 작다 (±5%)', (
        tester,
      ) async {
        final bed = await openParentScreen(tester, size);
        final title = tester.widget<Text>(
          find.descendant(
            of: candidate('Report'),
            matching: find.text('Report'),
          ),
        );
        final fontSize = title.style!.fontSize!;

        expect(fontSize, greaterThanOrEqualTo(17 * 0.85 * 0.95));
        expect(fontSize, lessThanOrEqualTo(17 * 0.85 * 1.05));
        await closeApp(tester, bed);
      });

      testWidgets('§5.5 A18 ④ 제목 글자 시작 x 는 캡처 22 의 150px ±6 ÷ 2.625 안이다', (
        tester,
      ) async {
        final bed = await openParentScreen(tester, size);
        final sheetLeft = tester.getRect(semantics('부모 연결 화면')).left;
        final x =
            tester
                .getTopLeft(
                  find.descendant(
                    of: candidate('Report'),
                    matching: find.text('Report'),
                  ),
                )
                .dx -
            sheetLeft;

        expect(x, greaterThanOrEqualTo(144 / dpr));
        expect(x, lessThanOrEqualTo(156 / dpr));
        await closeApp(tester, bed);
      });

      testWidgets('§5.5 A18 ⑤ 제목 → 목록 이름 세로 간격은 캡처 22 의 60px ±3 ÷ 2.625 안이다', (
        tester,
      ) async {
        final bed = await openParentScreen(tester, size);
        final title = find.descendant(
          of: candidate('Report'),
          matching: find.text('Report'),
        );
        final list = find.descendant(
          of: candidate('Report'),
          matching: find.text('업무'),
        );
        final gap = tester.getCenter(list).dy - tester.getCenter(title).dy;

        expect(gap, greaterThanOrEqualTo(57 / dpr));
        expect(gap, lessThanOrEqualTo(63 / dpr));
        await closeApp(tester, bed);
      });

      testWidgets('§5.5 A18 선택 원 가운데는 제목 줄 가운데와 거의 같은 높이다 (캡처 22: 2px 차이)', (
        tester,
      ) async {
        final bed = await openParentScreen(tester, size);
        final circle = find.descendant(
          of: candidate('Report'),
          matching: find.byWidgetPredicate(
            (w) =>
                w is Container &&
                w.decoration is BoxDecoration &&
                (w.decoration! as BoxDecoration).shape == BoxShape.circle,
          ),
        );
        final title = find.descendant(
          of: candidate('Report'),
          matching: find.text('Report'),
        );

        expect(
          (tester.getCenter(circle).dy - tester.getCenter(title).dy).abs(),
          lessThanOrEqualTo(4 / dpr),
        );
        await closeApp(tester, bed);
      });
    });
  }
}
