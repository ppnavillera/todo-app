import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/menu_steps.dart';
import '../../support/quick_add_steps.dart';
import '../../support/rows.dart';

/// 빠른 추가의 「#」 태그 단추·후보와 저장 때의 태그 떼기 (spec §5.7 [추정], D-16↔D-41, 4B-2 A18 기대값 표, 접근성 이름 계약 3장).
void main() {
  void seedTags(AppTestBed bed) {
    for (final (id, name) in [
      ('tg1', 'home'),
      ('tg2', 'work'),
      ('tg3', '업무'),
    ]) {
      bed.harness.remote.tables['tags']!.add(
        tableRow(
          'tags',
          id,
          changedAt: '2026-11-10T08:00:06.000000+00:00',
          extra: {'name': name},
        ),
      );
    }
  }

  Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await settle(tester);
  }

  /// 아래 시트가 올라오는 움직임(약 250ms)이 끝날 때까지 기다리며 빠른 추가를 연다.
  Future<void> openQuickAddDone(WidgetTester tester) async {
    await openQuickAdd(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
  }

  String fieldText(WidgetTester tester) =>
      tester.widget<TextField>(quickAddField).controller!.text;

  for (final (name, size) in const [
    ('아래 시트(411)', Size(411, 840)),
    ('가운데 대화상자(800)', Size(800, 600)),
  ]) {
    group('§5.7 A18 「#」 단추 $name', () {
      testWidgets(
        '§5.7 A18 「#」 단추 → 칸에 # 이 들어가고 기존 태그 후보가 뜬다 (제목 글 뒤면 공백을 먼저 넣는다)',
        (tester) async {
          final bed = await openMenuApp(tester, size: size, seed: seedTags);
          await openQuickAddDone(tester);
          await quickAddText(tester, '장보기');
          expect(semantics('빠른 추가 태그 후보 home'), findsNothing);

          await tapAndSettle(tester, semantics('빠른 추가 태그'));

          expect(fieldText(tester), '장보기 #');
          for (final tag in ['home', 'work', '업무']) {
            expect(semantics('빠른 추가 태그 후보 $tag'), findsOneWidget);
          }
          await closeQuickAddWithEsc(tester);
          await closeApp(tester, bed);
        },
      );

      testWidgets(
        '§5.7 A18 후보를 고르면 #home 과 공백이 채워지고 저장하면 제목에 # 이 남지 않고 태그가 붙는다',
        (tester) async {
          final bed = await openMenuApp(tester, size: size, seed: seedTags);
          await openQuickAddDone(tester);
          await quickAddText(tester, '장보기');
          await tapAndSettle(tester, semantics('빠른 추가 태그'));
          await tapAndSettle(tester, semantics('빠른 추가 태그 후보 home'));
          expect(fieldText(tester), '장보기 #home ');
          expect(
            semantics('빠른 추가 태그 후보 home'),
            findsNothing,
            reason: '골랐으니 후보가 닫힌다',
          );

          await sendQuickAdd(tester);

          final task = (await tester.runAsync(bed.harness.localTasks))!.single;
          expect(task['title'], '장보기');
          expect(task['tags'], ['home']);
          expect(bed.harness.remote.insertedPayloads.single['title'], '장보기');
          expect(bed.harness.remote.insertedPayloads.single['tags'], ['home']);
          await closeQuickAddWithEsc(tester);
          await closeApp(tester, bed);
        },
      );

      testWidgets('§5.7 A18 #ho 까지 치면 home 하나만 남는다 (# 뒤 글자로 거른다)', (
        tester,
      ) async {
        final bed = await openMenuApp(tester, size: size, seed: seedTags);
        await openQuickAddDone(tester);
        await quickAddText(tester, '장보기 #ho');
        await settle(tester);

        expect(semantics('빠른 추가 태그 후보 home'), findsOneWidget);
        expect(semantics('빠른 추가 태그 후보 work'), findsNothing);
        await closeQuickAddWithEsc(tester);
        await closeApp(tester, bed);
      });

      testWidgets(
        '§5.7 A18 기존 태그가 아닌 #zzz·#home 만 있는 글은 글자 그대로 저장한다 (새 태그를 만들지 않는다)',
        (tester) async {
          final bed = await openMenuApp(tester, size: size, seed: seedTags);
          await openQuickAddDone(tester);
          await typeAndSend(tester, 'a #zzz b');
          await typeAndSend(tester, '#home');

          final tasks = (await tester.runAsync(bed.harness.localTasks))!;
          expect([
            for (final t in tasks) t['title'],
          ], unorderedEquals(['a #zzz b', '#home']));
          for (final t in tasks) {
            expect(t['tags'], anyOf(isNull, isEmpty));
          }
          await closeQuickAddWithEsc(tester);
          await closeApp(tester, bed);
        },
      );
    });
  }

  group('§5.7 A18 A17 호출 화면의 태그와 글 속 태그', () {
    testWidgets(
      '§5.7 A18 태그 보기(home)에서 「x #work」 → 제목 x, 태그 home·work (중복 없이 합침)',
      (tester) async {
        final bed = await openMenuApp(tester, seed: seedTags);
        await tester.tap(menuLine('태그'));
        await settle(tester);
        await tester.tap(menuLine('home'));
        await settle(tester);
        await tester.pump(const Duration(seconds: 1));
        await openQuickAddDone(tester);

        await typeAndSend(tester, 'x #work');

        final task = (await tester.runAsync(bed.harness.localTasks))!.single;
        expect(task['title'], 'x');
        expect(task['tags'], ['home', 'work']);
        await closeQuickAddWithEsc(tester);
        await closeApp(tester, bed);
      },
    );

    testWidgets('§5.7 A18 태그 보기(home)에서 「#home x」 → 제목 x, 태그 home 하나', (
      tester,
    ) async {
      final bed = await openMenuApp(tester, seed: seedTags);
      await tester.tap(menuLine('태그'));
      await settle(tester);
      await tester.tap(menuLine('home'));
      await settle(tester);
      await tester.pump(const Duration(seconds: 1));
      await openQuickAddDone(tester);

      await typeAndSend(tester, '#home x');

      final task = (await tester.runAsync(bed.harness.localTasks))!.single;
      expect(task['title'], 'x');
      expect(task['tags'], ['home']);
      await closeQuickAddWithEsc(tester);
      await closeApp(tester, bed);
    });
  });
}
