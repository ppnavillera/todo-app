import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/quick_add_host.dart';
import '../../support/quick_add_steps.dart';

/// 「#」 후보 카드가 시트 밖으로 겹쳐 떠도 접근성 트리는 그대로다 (spec §5.7, 4B-3 A43·A45, 접근성 이름 계약 3장).
/// - 입력 칸의 접근성 노드 번호가 카드가 뜨고 질 때 바뀌지 않는다 (바뀌면 화면 읽기 프로그램이 칸을 잃는다).
/// - 읽는 순서는 칸 → 「#」 단추 → 후보 카드다 (카드는 위쪽에 그려져도 뒤에 읽는다).
void main() {
  Future<void> typeText(WidgetTester tester, String text) async {
    await tester.enterText(quickAddField, text);
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 50));
    await settle(tester);
  }

  /// 루트에서 읽는 순서대로 [label] 을 가진 노드의 위치(번호)를 돌려준다. 없으면 -1.
  int readingIndex(SemanticsNode root, String label) {
    var index = 0;
    var found = -1;
    void walk(SemanticsNode node) {
      if (node.label.contains(label) && found < 0) {
        found = index;
      }
      index++;
      for (final child in node.debugListChildrenInOrder(
        DebugSemanticsDumpOrder.traversalOrder,
      )) {
        walk(child);
      }
    }

    walk(root);
    return found;
  }

  SemanticsNode fieldNode(WidgetTester tester) =>
      tester.getSemantics(find.bySemanticsLabel('새 할 일 제목'));

  for (final (name, size) in const [
    ('아래 시트(411)', Size(411, 840)),
    ('가운데 대화상자(1280)', Size(1280, 900)),
  ]) {
    group('§5.7 A43 후보 카드와 접근성 $name', () {
      testWidgets('§5.7 A43 입력 칸의 접근성 노드 번호가 카드가 뜨고 질 때 바뀌지 않는다', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await openQuickAddHost(tester, size: size);
        await typeText(tester, '장보기');
        final before = fieldNode(tester).id;

        await typeText(tester, '장보기 #');
        expect(find.text('#home'), findsOneWidget);
        expect(fieldNode(tester).id, before, reason: '카드가 뜬 뒤');

        await typeText(tester, '장보기');
        expect(find.text('#home'), findsNothing);
        expect(fieldNode(tester).id, before, reason: '카드가 진 뒤');

        await closeQuickAddHost(tester);
        handle.dispose();
      });

      testWidgets('§5.7 A43 읽는 순서는 칸 → 「#」 단추 → 후보 카드 순이다', (tester) async {
        final handle = tester.ensureSemantics();
        await openQuickAddHost(tester, size: size);
        await typeText(tester, '장보기 #');

        final root = tester
            .binding
            .renderViews
            .single
            .owner!
            .semanticsOwner!
            .rootSemanticsNode!;
        final field = readingIndex(root, '새 할 일 제목');
        final tag = readingIndex(root, '빠른 추가 태그');
        final candidate = readingIndex(root, '빠른 추가 태그 후보 home');

        expect(field, greaterThanOrEqualTo(0));
        expect(tag, greaterThan(field), reason: '「#」 단추는 칸 뒤');
        expect(candidate, greaterThan(tag), reason: '후보 카드는 「#」 단추 뒤');
        await closeQuickAddHost(tester);
        handle.dispose();
      });

      testWidgets('§5.7 A43 후보 줄은 이름이 「빠른 추가 태그 후보 이름」 인 버튼이고 누르면 고른다', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await openQuickAddHost(tester, size: size);
        await typeText(tester, '장보기 #');

        final node = tester.getSemantics(semantics('빠른 추가 태그 후보 home'));
        expect(node.getSemanticsData().flagsCollection.isButton, isTrue);
        tester.semantics.tap(find.semantics.byLabel('빠른 추가 태그 후보 home'));
        await settle(tester);

        expect(
          tester.widget<TextField>(quickAddField).controller!.text,
          '장보기 #home ',
        );
        await closeQuickAddHost(tester);
        handle.dispose();
      });
    });
  }
}
