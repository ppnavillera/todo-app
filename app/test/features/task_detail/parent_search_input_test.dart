import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/menu_steps.dart';
import '../../support/sync_harness.dart';

/// 부모 연결 화면 검색 칸 입력 안정성 (spec §5.5, 4B-2 A19, 4B-1 A16 교훈): 글자를 하나씩 쳐서 후보가 걸러지는 동안에도
/// 입력 칸의 접근성 노드 번호가 바뀌지 않고 글자가 빠지지 않는다 (4A-2 에서 글자가 사라진 유형).
void main() {
  for (final (name, size) in const [
    ('아래 시트(411)', Size(411, 840)),
    ('오른쪽 패널(1400)', Size(1400, 900)),
  ]) {
    testWidgets(
      '§5.5 A19 $name: 「부모 검색」 에 한 글자씩 쳐도 접근성 노드 번호가 같고 글자가 빠지지 않는다',
      (tester) async {
        final handle = tester.ensureSemantics();
        final bed = await openDetailApp(
          tester,
          size: size,
          seed: (b) => b.harness.remote.addTask(
            taskIn('p1', SyncHarness.inboxId, title: 'Report', sortOrder: 5),
          ),
        );
        await openRow(tester, '장보기');
        await tester.tap(semantics('상세 더보기'));
        await settle(tester);
        await tester.pump(const Duration(milliseconds: 500));
        await tester.tap(semantics('부모 작업 연결'));
        await settle(tester);
        await tester.pump(const Duration(milliseconds: 500));
        await settle(tester);

        final field = find.descendant(
          of: semantics('부모 검색'),
          matching: find.byType(TextField),
        );
        final editable = find.descendant(
          of: field,
          matching: find.byType(EditableText),
        );
        List<int> shape() {
          final ids = <int>[];
          SemanticsNode? node = tester.getSemantics(editable);
          while (node != null) {
            ids.add(node.id);
            node = node.parent;
          }
          return ids;
        }

        final before = shape();
        var text = '';
        for (final ch in 'repo'.split('')) {
          text += ch;
          await tester.enterText(field, text);
          await tester.pump();
          expect(shape(), before, reason: '「$text」를 친 뒤에도 같은 노드');
        }
        expect(tester.widget<TextField>(field).controller!.text, 'repo');
        await settle(tester);
        expect(semantics('부모 후보 Report'), findsOneWidget);
        expect(semantics('부모 후보 책 반납'), findsNothing);
        handle.dispose();
        await closeApp(tester, bed);
      },
    );
  }
}
