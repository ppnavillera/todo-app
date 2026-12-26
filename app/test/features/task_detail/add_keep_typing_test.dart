import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';

import 'add_enter_leave_test.dart' show App, Why;

/// 「항목 추가」에 Enter 를 치고 저장이 끝나기 전에 이어 친 글 (spec §5.5, 3C 재검수 G3 와 같은 길). 저장이 늦어도 친 글은
/// 칸에 들어가고, 보낸 것과 섞이거나 두 번 더해지지 않는다. 글은 `enterText` 로 넣지 않는다: 칸을 다시 눌러 포커스가 빠진 것과
/// 보낸 글 뒤에 붙는 것을 가린다.
void main() {
  FocusNode node(App app) =>
      app.tester.widget<TextField>(app.addField).focusNode!;

  /// 포커스가 있는 「항목 추가」 칸에 지금 글 뒤로 [more] 를 친다. 포커스가 없으면 갈 곳이 없다.
  Future<void> typeMore(App app, String more) async {
    if (!node(app).hasFocus) {
      return;
    }
    final next = app.fieldText + more;
    app.tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(offset: next.length),
      ),
    );
    await app.tester.pump();
  }

  Future<List<String>> titles(App app) async {
    final rows = (await app.tester.runAsync(
      () => app.store.allRows('checklist_items'),
    ))!;
    rows.sort(
      (a, b) => (a['sort_order']! as num).compareTo(b['sort_order']! as num),
    );
    return [
      for (final r in rows)
        if (r['task_id'] == 'c1' && r['deleted_at'] == null) '${r['title']}',
    ];
  }

  Future<App> start(WidgetTester tester, {int items = 2}) async {
    final app = App(tester, web: false);
    await app.start(items: items);
    return app;
  }

  testWidgets('§5.5 Enter 뒤에도 「항목 추가」 칸의 포커스와 입력 연결이 그대로이고 칸은 비어 있다', (
    tester,
  ) async {
    final app = await start(tester);
    await app.type('계란');
    final gate = app.arm(Why.ok);
    await app.enter();
    expect(node(app).hasFocus, isTrue);
    expect(tester.testTextInput.hasAnyClients, isTrue);
    expect(app.fieldText, '');
    gate.complete();
    await app.pause();
    await app.close();
  });

  testWidgets('§5.5 한글 조합 중의 Enter: 글 전체가 한 번 더해지고 비운 칸에 조합이 남지 않는다', (
    tester,
  ) async {
    final app = await start(tester);
    await app.type('');
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '계란',
        selection: TextSelection.collapsed(offset: 2),
        composing: TextRange(start: 1, end: 2),
      ),
    );
    await tester.pump();
    final gate = app.arm(Why.ok);
    await app.enter();
    // 자판에는 빈 칸과 끝난 조합을 알린다: 남은 조합을 다시 넣을 자리가 없다.
    expect(tester.testTextInput.editingState!['text'], '');
    expect(tester.testTextInput.editingState!['composingBase'], -1);
    expect(app.fieldText, '');
    expect(node(app).hasFocus, isTrue);
    gate.complete();
    await app.pause();
    expect(app.fieldText, '');
    expect(await titles(app), ['항목0', '항목1', '계란']);
    await app.close();
  });

  testWidgets('§5.5 빈 칸의 Enter 는 전처럼 칸의 포커스를 놓는다', (tester) async {
    final app = await start(tester);
    await app.type('');
    await app.enter();
    await app.pause();
    expect(node(app).hasFocus, isFalse);
    await app.close();
  });

  testWidgets('§5.5 더하는 중의 빈 Enter 는 포커스를 놓지 않는다: 이어 친 글이 남는다', (tester) async {
    final app = await start(tester);
    await app.type('계란');
    final gate = app.arm(Why.ok);
    await app.enter();
    await app.enter();
    expect(node(app).hasFocus, isTrue);
    await typeMore(app, '우유');
    gate.complete();
    await app.pause();
    expect(app.fieldText, '우유');
    await app.close();
  });

  testWidgets('§5.5 웹: 합쳐 돌려놓은 글을 더한 뒤 다시 열어도 두 번 생기지 않고 잃지 않는다', (
    tester,
  ) async {
    final app = App(tester, web: true);
    await app.start();
    await app.type('계란');
    final gate = app.arm(Why.disk);
    await app.enter();
    await typeMore(app, '우유');
    gate.complete();
    await app.pause();
    expect(app.fieldText, '계란 우유');
    await app.enter();
    await app.pause();
    app.bed.auth.signOutRemotely();
    await settle(tester, rounds: 8);
    await app.signInAgain();
    await app.pause();
    expect(await titles(app), ['항목0', '항목1', '계란 우유']);
    await app.close();
  });

  testWidgets('§5.5 웹: 합쳐 돌려놓은 채 페이지가 죽으면 그 글이 한 번 더해진다', (tester) async {
    final app = App(tester, web: true);
    await app.start();
    await app.type('계란');
    final gate = app.arm(Why.disk);
    await app.enter();
    await typeMore(app, '우유');
    gate.complete();
    await app.pause();
    app.bed.auth.signOutRemotely();
    await settle(tester, rounds: 8);
    await app.signInAgain();
    await app.pause();
    expect(await titles(app), ['항목0', '항목1', '계란 우유']);
    await app.close();
  });

  testWidgets('§5.5 저장 중에 친 다음 글은 칸에 남고 보낸 것만 더해진다', (tester) async {
    final app = await start(tester);
    await app.type('계란');
    final gate = app.arm(Why.ok);
    await app.enter();
    await typeMore(app, '우유');
    gate.complete();
    await app.pause();
    expect(app.fieldText, '우유');
    expect(await titles(app), ['항목0', '항목1', '계란']);
    await app.close();
  });

  testWidgets('§5.5 저장 중에 다음 글과 Enter: 둘이 차례로 하나씩 더해진다', (tester) async {
    final app = await start(tester);
    await app.type('계란');
    final gate = app.arm(Why.ok);
    await app.enter();
    await typeMore(app, '우유');
    await app.enter();
    gate.complete();
    await app.pause();
    expect(app.fieldText, '');
    expect(await titles(app), ['항목0', '항목1', '계란', '우유']);
    await app.close();
  });

  group('§5.5 저장이 늦게 실패하면 칸에 둘 다 남는다', () {
    for (final (name, why, items) in const [
      ('저장소 오류', Why.disk, 2),
      ('무료 한도', Why.limit, 19),
    ]) {
      testWidgets('$name · 이어 친 글 없음', (tester) async {
        final app = await start(tester, items: items);
        await app.type('계란');
        final gate = app.arm(why);
        await app.enter();
        gate.complete();
        await app.pause();
        expect(app.fieldText, '계란');
        await app.close();
      });

      testWidgets('$name · 이어 친 글 있음', (tester) async {
        final app = await start(tester, items: items);
        await app.type('계란');
        final gate = app.arm(why);
        await app.enter();
        await typeMore(app, '우유');
        gate.complete();
        await app.pause();
        expect(app.fieldText, '계란 우유');
        await app.close();
      });
    }

    testWidgets('무료 한도에서 차례로 보낸 둘은 보낸 순서로 남고 그 뒤에 치던 글이 온다', (tester) async {
      final app = await start(tester, items: 19);
      await app.type('계란');
      final gate = app.arm(Why.limit);
      await app.enter();
      await typeMore(app, '우유');
      await app.enter();
      await typeMore(app, '빵');
      gate.complete();
      await app.pause();
      expect(app.fieldText, '계란 우유 빵');
      expect(await titles(app), hasLength(19), reason: '무료 한도');
      await app.close();
    });
  });
}
