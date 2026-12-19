import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/menu_steps.dart';
import '../../support/quick_add_steps.dart';
import '../../support/rows.dart';

/// 빠른 추가 칸 입력 안정성 (spec §5.7, 4B-2 A19, 4B-1 A16 교훈): 글자를 하나씩 쳐도, 「#」 후보가 칸 아래에 나타나는 순간에도
/// 입력 칸의 접근성 노드 번호가 바뀌지 않는다 (4A-2 에서 글자가 사라진 유형).
void main() {
  for (final (name, size) in const [
    ('아래 시트(411)', Size(411, 840)),
    ('가운데 대화상자(1280)', Size(1280, 900)),
  ]) {
    testWidgets(
      '§5.7 A19 $name: 「ab12」·「#ho」→「#home」 을 한 글자씩 쳐도 칸의 접근성 노드 번호가 같고 글자가 빠지지 않는다',
      (tester) async {
        final handle = tester.ensureSemantics();
        final bed = await openMenuApp(
          tester,
          size: size,
          seed: (bed) {
            for (final (id, tag) in [('tg1', 'home'), ('tg2', 'work')]) {
              bed.harness.remote.tables['tags']!.add(
                tableRow(
                  'tags',
                  id,
                  changedAt: '2026-11-10T08:00:06.000000+00:00',
                  extra: {'name': tag},
                ),
              );
            }
          },
        );
        await openQuickAdd(tester);
        await tester.pump(const Duration(milliseconds: 500));
        await settle(tester);

        final editable = find.descendant(
          of: quickAddField,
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
        Future<void> typeEach(String full) async {
          var text = '';
          for (final ch in full.split('')) {
            text += ch;
            await tester.enterText(quickAddField, text);
            await tester.pump();
            expect(shape(), before, reason: '「$text」를 친 뒤에도 같은 노드');
          }
          expect(
            tester.widget<TextField>(quickAddField).controller!.text,
            full,
          );
        }

        await typeEach('ab12');
        await tester.enterText(quickAddField, '');
        await tester.pump();
        await typeEach('#ho');
        expect(
          semantics('빠른 추가 태그 후보 home'),
          findsOneWidget,
          reason: '후보가 입력 중에 나타났다',
        );
        await typeEach('#home');
        handle.dispose();
        await closeQuickAddWithEsc(tester);
        await closeApp(tester, bed);
      },
    );
  }

  for (final (name, size) in const [
    ('아래 시트(411)', Size(411, 840)),
    ('가운데 대화상자(1280)', Size(1280, 900)),
  ]) {
    testWidgets(
      '§5.7 A19 $name: 「ab」 뒤 「#」 단추를 누르고 「ho」 를 한 글자씩 이어 치면 칸에 글자가 들어가고 후보가 걸러진다 (칸이 포커스를 유지한다)',
      (tester) async {
        final handle = tester.ensureSemantics();
        final bed = await openMenuApp(
          tester,
          size: size,
          seed: (bed) {
            for (final (id, tag) in [('tg1', 'home'), ('tg2', 'work')]) {
              bed.harness.remote.tables['tags']!.add(
                tableRow(
                  'tags',
                  id,
                  changedAt: '2026-11-10T08:00:06.000000+00:00',
                  extra: {'name': tag},
                ),
              );
            }
          },
        );
        await openQuickAdd(tester);
        await tester.pump(const Duration(milliseconds: 500));
        await settle(tester);

        await tester.enterText(quickAddField, 'ab');
        await tester.pump();
        await tester.tap(semantics('빠른 추가 태그'));
        await settle(tester);

        final field = tester.widget<TextField>(quickAddField);
        expect(field.controller!.text, 'ab #');
        expect(
          field.focusNode!.hasPrimaryFocus,
          isTrue,
          reason: '「#」 단추를 눌러도 입력 칸이 포커스를 가진다',
        );
        expect(
          tester.testTextInput.hasAnyClients,
          isTrue,
          reason: '입력 연결이 칸에 붙어 있다',
        );
        var text = 'ab #';
        for (final ch in 'ho'.split('')) {
          text += ch;
          await tester.enterText(quickAddField, text);
          await tester.pump();
          expect(field.controller!.text, text);
        }
        expect(semantics('빠른 추가 태그 후보 home'), findsOneWidget);
        expect(semantics('빠른 추가 태그 후보 work'), findsNothing);
        handle.dispose();
        await closeQuickAddWithEsc(tester);
        await closeApp(tester, bed);
      },
    );
  }
}
