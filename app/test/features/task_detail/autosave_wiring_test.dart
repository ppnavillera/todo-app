import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';

/// 상세의 제목·본문 자동 저장 연결 (spec §5.2 [확인], 4B-1 계약 A12·A16, 단계 3).
/// 시계는 가짜 시계·가짜 예약 실행기라 지연이 정확히 맞는지 본다.
void main() {
  Duration d(int milliseconds) => Duration(milliseconds: milliseconds);

  Finder titleEditable() => find.descendant(
    of: detailTitleField,
    matching: find.byType(EditableText),
  );
  Finder bodyEditable() =>
      find.descendant(of: detailBodyField, matching: find.byType(EditableText));

  List<int> shape(WidgetTester tester, Finder editable) {
    final ids = <int>[];
    SemanticsNode? node = tester.getSemantics(editable);
    while (node != null) {
      ids.add(node.id);
      node = node.parent;
    }
    return ids;
  }

  testWidgets('§5.2 같은 값을 다시 넣으면 저장을 부르지 않는다 (updateRow 0번)', (tester) async {
    final bed = await openDetailApp(tester);
    await openRow(tester, '장보기');
    await tester.tap(detailTitleField);
    await tester.pump();
    await tester.enterText(detailTitleField, '장보기');
    await advanceApp(tester, bed, d(5000));
    expect(bed.harness.remote.updateCalls, isEmpty);
    await closeApp(tester, bed);
  });

  testWidgets(
    '§5.2 4B-1 권장 1 글자는 그대로 두고 커서만 옮기면 저장 요청이 0건이다 (제목·본문, 키보드 입력으로도)',
    (tester) async {
      final bed = await openDetailApp(tester);
      await openRow(tester, '장보기');

      for (final (field, base) in [
        (detailTitleField, '장보기'),
        (detailBodyField, '우유'),
      ]) {
        await tester.tap(field);
        await tester.pump();
        final controller = tester.widget<TextField>(field).controller!;
        expect(controller.text, base);
        // 컨트롤러로 커서만 옮긴다.
        controller.selection = const TextSelection.collapsed(offset: 1);
        await tester.pump();
        // 키보드 입력 쪽에서 같은 글자에 커서만 다른 값이 와도 같다.
        tester.testTextInput.updateEditingValue(
          TextEditingValue(
            text: base,
            selection: TextSelection.collapsed(offset: base.length),
          ),
        );
        await tester.pump();
        tester.testTextInput.updateEditingValue(
          TextEditingValue(
            text: base,
            selection: const TextSelection(baseOffset: 0, extentOffset: 1),
          ),
        );
        await advanceApp(tester, bed, d(5000));
      }
      expect(
        bed.harness.remote.updateCalls,
        isEmpty,
        reason: '커서 이동은 값이 바뀐 것이 아니다',
      );
      await closeApp(tester, bed);
    },
  );

  testWidgets('§5.2 한 번 치면 150ms 뒤에 저장되고 값은 서버까지 간다', (tester) async {
    final bed = await openDetailApp(tester);
    await openRow(tester, '장보기');
    await tester.enterText(detailTitleField, '장보기 목록');
    await advanceApp(tester, bed, d(149));
    expect(bed.harness.remote.updateCalls, isEmpty, reason: '149ms 에는 아직');
    await advanceApp(tester, bed, d(1));
    await settle(tester);
    final call = bed.harness.remote.updateCalls.single;
    expect(call.changes['title'], '장보기 목록');
    expect(call.changes.containsKey('content'), isFalse, reason: '바뀐 열만 나간다');
    expect(bed.harness.remote.serverTaskById('t1')!['title'], '장보기 목록');
    await closeApp(tester, bed);
  });

  testWidgets(
    '§5.2 예: 100ms 간격으로 두 글자를 치면 첫 예약(150ms)이 실행 순간의 최신 값(두 글자)을 한 번 저장한다',
    (tester) async {
      final bed = await openDetailApp(tester);
      await openRow(tester, '장보기');
      await tester.enterText(detailTitleField, '가');
      await advanceApp(tester, bed, d(100));
      await tester.enterText(detailTitleField, '가나');
      await advanceApp(tester, bed, d(49));
      expect(
        bed.harness.remote.updateCalls,
        isEmpty,
        reason: '첫 글자 뒤 149ms 까지는 저장 전',
      );
      await advanceApp(tester, bed, d(1));
      await settle(tester);
      expect(bed.harness.remote.updateCalls.length, 1);
      expect(bed.harness.remote.updateCalls.single.changes['title'], '가나');
      await closeApp(tester, bed);
    },
  );

  testWidgets(
    '§5.2 A16 제목·본문 칸에 글자를 하나씩 쳐도 입력 칸의 접근성 구조(노드 번호·부모 줄)가 바뀌지 않는다',
    (tester) async {
      final handle = tester.ensureSemantics();
      final bed = await openDetailApp(tester);
      await openRow(tester, '장보기');

      for (final (field, editable, base) in [
        (detailTitleField, titleEditable(), '장보기'),
        (detailBodyField, bodyEditable(), '우유'),
      ]) {
        final before = shape(tester, editable);
        var text = base;
        for (final ch in ['가', '나', '다', '라']) {
          text += ch;
          await tester.enterText(field, text);
          await tester.pump();
          expect(
            shape(tester, editable),
            before,
            reason: '「$text」를 친 뒤에도 같은 노드',
          );
        }
        await tester.enterText(field, '');
        await tester.pump();
        expect(shape(tester, editable), before, reason: '다 지워도 같은 노드');
      }
      handle.dispose();
      await closeApp(tester, bed);
    },
  );

  testWidgets(r'§5.2 A12 본문의 \r\n·\r 은 \n 으로 바뀌어 저장된다', (tester) async {
    final bed = await openDetailApp(tester);
    await openRow(tester, '장보기');
    await tester.enterText(detailBodyField, '가\r\n나\r다');
    await advanceApp(tester, bed, d(200));
    await settle(tester);
    expect(bed.harness.remote.updateCalls.single.changes['content'], '가\n나\n다');
    await closeApp(tester, bed);
  });
}
