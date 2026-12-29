import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/screen_strings.dart' as str;
import 'package:todo_app/features/task_detail/tag_widgets.dart';
import 'package:todo_app/platform/input_focus/web/input_focus_web.dart' as web;

import '../../support/app_harness.dart';
import 'add_enter_leave_test.dart' show App, Why;

/// 태그 입력 막대에서 Enter 뒤 저장이 끝나기 전에 이어 친 글 (spec §5.11.11, Q256). 저장이 늦어도 친 글은 칸에 들어가고,
/// 저장하지 못한 글은 그 앞에 돌아온다. 글은 `enterText` 로 넣지 않는다: 칸을 다시 눌러 포커스가 빠진 것을 가린다.
void main() {
  final field = find.descendant(
    of: find.byKey(const Key('tag-field-box')),
    matching: find.byType(TextField),
  );

  TextField bar(App app) => app.tester.widget<TextField>(field);
  String text(App app) => bar(app).controller!.text;

  Future<App> start(WidgetTester tester) async {
    final app = App(tester, web: false);
    await app.start();
    await tester.tap(semantics('태그 입력'));
    await app.pause();
    return app;
  }

  /// 포커스가 있는 태그 칸에 지금 글 뒤로 [more] 를 친다. 포커스가 없으면 갈 곳이 없다.
  Future<void> type(App app, String more) async {
    if (!bar(app).focusNode!.hasFocus) {
      return;
    }
    final next = text(app) + more;
    app.tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(offset: next.length),
      ),
    );
    await app.tester.pump();
  }

  Future<List<String>> attached(App app) async {
    final row = (await app.tester.runAsync(
      () => app.store.getRow('tasks', 'c1'),
    ))!;
    return [for (final t in (row['tags'] as List? ?? const [])) '$t'];
  }

  Future<List<String>> tagRows(App app) async => [
    for (final r in (await app.tester.runAsync(
      () => app.store.allRows('tags'),
    ))!)
      '${r['name']}',
  ];

  testWidgets('§5.11.11 Q256 Enter 직후: 칸은 비고 포커스가 그대로이며 이어 친 글이 남는다', (
    tester,
  ) async {
    final app = await start(tester);
    await type(app, '집');
    final gate = app.arm(Why.ok);
    await app.enter();
    expect(text(app), '');
    expect(bar(app).focusNode!.hasFocus, isTrue);
    expect(tester.testTextInput.hasAnyClients, isTrue);
    await type(app, '회사');
    gate.complete();
    await app.pause();
    expect(text(app), '회사');
    expect(await attached(app), ['집']);
    await app.close();
  });

  testWidgets('§5.11.11 Q256 저장 실패: 보낸 글을 돌려놓고 그사이 친 글을 덮지 않는다', (
    tester,
  ) async {
    final app = await start(tester);
    await type(app, '집');
    final gate = app.arm(Why.disk);
    await app.enter();
    await type(app, '회사');
    gate.complete();
    await app.pause();
    expect(text(app), '집 회사');
    expect(await attached(app), isEmpty);
    expect(find.text(str.saveFailedNotice), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await app.close();
  });

  testWidgets('§5.11.11 Q256 저장 실패 전에 칸을 닫으면 다시 열 때 글이 돌아온다', (tester) async {
    final app = await start(tester);
    await type(app, '집');
    final gate = app.arm(Why.disk);
    await app.enter();
    await tester.tap(semantics('태그 입력'));
    await app.pause();
    gate.complete();
    await app.pause();
    // 저장 실패 안내가 입력 막대를 가리는 동안을 지나서 다시 연다.
    await tester.pump(const Duration(seconds: 5));
    await app.pause();
    await tester.tap(semantics('태그 입력'));
    await app.pause();
    expect(text(app), '집');
    await app.close();
  });

  testWidgets('§5.11.11 Q256 빠른 연속 Enter: 친 순서대로 붙고 같은 새 이름은 태그 하나다', (
    tester,
  ) async {
    final app = await start(tester);
    final gate = app.arm(Why.ok);
    for (final name in ['Zed', 'zed', 'alpha']) {
      await type(app, name);
      await app.enter();
    }
    expect(text(app), '');
    gate.complete();
    await app.pause();
    await app.pause();
    expect(await attached(app), ['Zed', 'alpha']);
    expect(
      (await tagRows(app)).where((n) => n.toLowerCase() == 'zed'),
      hasLength(1),
    );
    await app.close();
  });

  testWidgets('§5.11.11 Q256 빈 칸의 Enter 뒤에도 이어 칠 수 있다', (tester) async {
    final app = await start(tester);
    await app.enter();
    await app.pause();
    await type(app, '집');
    expect(text(app), '집');
    await app.close();
  });

  testWidgets('§5.11.11 Q256 후보를 눌러 붙이는 동안 친 글을 지우지 않는다', (tester) async {
    final app = await start(tester);
    await type(app, 'alpha');
    await app.enter();
    await app.pause();
    await tester.tap(semantics('태그 입력'));
    await app.pause();
    await tester.tap(semantics('책 반납 열기'));
    await app.pause();
    await tester.tap(semantics('태그 입력'));
    await app.pause();
    await type(app, 'al');
    final gate = app.arm(Why.ok);
    await tester.tap(semantics(str.a11yTagCandidate('alpha')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(text(app), '');
    await type(app, '새글');
    gate.complete();
    await app.pause();
    expect(text(app), '새글');
    await app.close();
  });

  testWidgets('§5.11.11 Q256 접근성 켠 웹: 태그 칸의 Enter 가 입력 연결을 다시 열지 않는다', (
    tester,
  ) async {
    final controller = TextEditingController();
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    final names = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TagInputField(
            controller: controller,
            focusNode: focus,
            onAttach: names.add,
            inputAction: web.keepTypingInputAction,
          ),
        ),
      ),
    );
    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '집');
    final configured = tester.testTextInput.setClientArgs!['inputAction'];
    tester.testTextInput.log.clear();
    await tester.testTextInput.receiveAction(
      TextInputAction.values.firstWhere((a) => '$a' == configured),
    );
    await tester.pump();
    final methods = [for (final c in tester.testTextInput.log) c.method];
    expect(methods, isNot(contains('TextInput.clearClient')));
    expect(methods, isNot(contains('TextInput.setClient')));
    expect(names, ['집']);
    expect(focus.hasFocus, isTrue);
  });
}
