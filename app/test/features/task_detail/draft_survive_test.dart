import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app.dart';
import 'package:todo_app/app/app_services.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/features/task_detail/task_detail_view.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/quick_add_steps.dart';
import '../../support/sync_harness.dart';
import 'add_enter_leave_test.dart' show App, GateStore, Why;

/// 앱이 꺼져도 남는 저장 전 글 (spec §5.5·§5.7, E5·Q233, Q235, 사람 결정 2026-12-26: 친 글을 보관하고 다음에 열 때 칸에
/// 되살린다. 강제 종료나 저장할 틈이 없는 종료는 뺀다). 안드로이드(치던 글 기록 없음)만이다.
///
/// 「앱이 죽음」은 세션을 끝내지 않고 DB 를 닫은 뒤 같은 파일로 앱을 새로 띄운다. 닫는 길에서 뒤늦게 적는 것은 닿지 않는다.
/// 홈 단추·화면 끄기·다른 앱으로 가기는 위젯 시험에서 모두 「가려짐」 하나다. 셋을 따로 보는 것은 기기 확인에 남는다.
void main() {
  var runs = 0;

  Future<void> show(App app) async {
    await app.lifecycle(AppLifecycleState.hidden);
    await app.lifecycle(AppLifecycleState.inactive);
    await app.lifecycle(AppLifecycleState.resumed);
  }

  /// 앱을 죽이고 같은 DB 파일로 다시 띄운다.
  Future<void> dieAndRestart(App app) async {
    final tester = app.tester;
    final old = app.bed.harness;
    await tester.runAsync(() => app.store.close());
    await tester.pumpWidget(const SizedBox.shrink());
    await settle(tester, rounds: 8);
    tester.takeException();
    if (tester.binding.lifecycleState case final state?
        when state != AppLifecycleState.resumed) {
      await show(app);
    }
    var made = 0;
    final run = ++runs;
    final store = GateStore(AppDatabase(NativeDatabase(app.file)));
    app
      ..store = store
      ..bed = AppTestBed(
        signedInUserId: 'user-a',
        harness: SyncHarness.create(
          store: store,
          remote: old.remote,
          clock: old.clock,
          scheduler: old.scheduler,
          newId: () => 'run$run-${++made}',
        ),
      );
    await tester.pumpWidget(TodoApp(services: app.bed.services));
    await settle(tester, rounds: 20);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester, rounds: 12);
  }

  Future<App> start(WidgetTester tester, {int items = 2}) async {
    final app = App(tester, web: false);
    await app.start(items: items);
    return app;
  }

  Future<void> reopenList(App app) async {
    await openRow(app.tester, '준비물');
    await app.pause();
  }

  Future<List<String>> titles(App app) async {
    final rows = (await app.tester.runAsync(
      () => app.store.allRows('checklist_items'),
    ))!;
    return [
      for (final r in rows)
        if (r['task_id'] == 'c1' && r['deleted_at'] == null) '${r['title']}',
    ];
  }

  Finder notice() => find.textContaining('개수 제한에 도달');

  Future<void> hide(App app) async {
    await app.lifecycle(AppLifecycleState.inactive);
    await app.lifecycle(AppLifecycleState.hidden);
    await app.lifecycle(AppLifecycleState.paused);
  }

  group('§5.5 E5 항목 19개(무료 한도)에서 친 스무 번째 글', () {
    for (final (name, leave) in <(String, Future<void> Function(App))>[
      ('뒤로 가기', (app) => pressEscape(app.tester)),
      ('홈 단추·화면 끄기·다른 앱 (가려짐)', hide),
      (
        'Enter 를 친 뒤 뒤로 가기',
        (app) async {
          await app.enter();
          await app.pause();
          await pressEscape(app.tester);
        },
      ),
    ]) {
      testWidgets('$name → 앱이 죽음 → 다시 열면 칸에 있고 한도를 알린다', (tester) async {
        final app = await start(tester, items: 19);
        await app.type('계란');
        await leave(app);
        await app.pause();
        await dieAndRestart(app);
        await reopenList(app);
        expect(app.fieldText, '계란');
        expect(notice(), findsOneWidget);
        expect(await titles(app), hasLength(19));
        await app.close();
      });
    }

    testWidgets('되살린 글을 지우고 나가면 다시 살아나지 않는다', (tester) async {
      final app = await start(tester, items: 19);
      await app.type('계란');
      await pressEscape(tester);
      await app.pause();
      await dieAndRestart(app);
      await reopenList(app);
      await app.type('');
      await app.pause();
      await pressEscape(tester);
      await app.pause();
      await dieAndRestart(app);
      await reopenList(app);
      expect(app.fieldText, '');
      await app.close();
    });

    testWidgets('되살린 글을 그대로 두고 나갔다가 또 죽어도 남는다', (tester) async {
      final app = await start(tester, items: 19);
      await app.type('계란');
      await pressEscape(tester);
      await app.pause();
      await dieAndRestart(app);
      await dieAndRestart(app);
      await reopenList(app);
      expect(app.fieldText, '계란');
      await pressEscape(tester);
      await app.pause();
      await dieAndRestart(app);
      await reopenList(app);
      expect(app.fieldText, '계란');
      await app.close();
    });
  });

  group('§5.5 저장이 늦는 사이 앱이 죽으면 보낸 글이 칸에 남는다', () {
    for (final (name, leave) in <(String, Future<void> Function(App))>[
      ('Enter 만', (app) => app.enter()),
      (
        'Enter 뒤 뒤로 가기',
        (app) async {
          await app.enter();
          await pressEscape(app.tester);
        },
      ),
      ('치고 뒤로 가기', (app) => pressEscape(app.tester)),
      ('치고 가려짐', hide),
    ]) {
      testWidgets(name, (tester) async {
        final app = await start(tester);
        await app.type('계란');
        app.arm(Why.ok); // 풀지 않는다
        await leave(app);
        await app.pause();
        expect(await titles(app), hasLength(2), reason: '아직 더해지지 않았다');
        await dieAndRestart(app);
        await reopenList(app);
        expect(app.fieldText, '계란');
        expect(notice(), findsNothing);
        await app.close();
      });
    }

    testWidgets('보낸 둘과 치던 글은 보낸 순서로 한 칸에 남는다', (tester) async {
      final app = await start(tester);
      await app.type('계란');
      app.arm(Why.ok);
      await app.enter();
      await app.type('우유');
      await app.enter();
      await app.type('빵');
      await hide(app);
      await app.pause();
      await dieAndRestart(app);
      await reopenList(app);
      expect(app.fieldText, '계란 우유 빵');
      await app.close();
    });
  });

  testWidgets('§5.5 E5 앱이 살아 있을 때 다시 열어도 칸에 있고 한도를 알린다', (tester) async {
    final app = await start(tester, items: 19);
    await app.type('계란');
    await pressEscape(tester);
    await app.pause();
    await reopenList(app);
    expect(app.fieldText, '계란');
    // 떠날 때의 안내(목록 화면)와 따로, 다시 연 상세에서 알린다.
    expect(
      find.descendant(of: find.byType(TaskDetailView), matching: notice()),
      findsOneWidget,
    );
    await app.close();
  });

  testWidgets('§5.5 당겨오기처럼 DB 를 잡은 트랜잭션이 있어도 친 글이 칸에 들어가고 보낸 것은 저장된다', (
    tester,
  ) async {
    final app = await start(tester);
    await app.type('계란');
    final hold = Completer<void>();
    unawaited(app.store.transaction(() => hold.future));
    await tester.pump();
    await app.enter();
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '우유',
        selection: TextSelection.collapsed(offset: 2),
      ),
    );
    await tester.pump(const Duration(seconds: 3));
    expect(app.fieldText, '우유');
    hold.complete();
    await app.pause();
    expect(app.fieldText, '우유');
    expect(await titles(app), ['항목0', '항목1', '계란']);
    await app.close();
  });

  testWidgets('§5.5 더해진 글은 되살리지 않는다 (두 번 생기지 않는다)', (tester) async {
    final app = await start(tester);
    await app.type('계란');
    await app.enter();
    await app.pause();
    await app.type('우유');
    await hide(app);
    await app.pause();
    await dieAndRestart(app);
    await reopenList(app);
    expect(app.fieldText, '');
    expect(await titles(app), ['항목0', '항목1', '계란', '우유']);
    await app.close();
  });

  group('§5.7 Q235 빠른 추가에 치던 글', () {
    Future<App> openQuick(WidgetTester tester) async {
      final app = await start(tester);
      await pressEscape(tester);
      await app.pause();
      await openQuickAdd(tester);
      await app.pause();
      return app;
    }

    String quickText(App app) =>
        app.tester.widget<TextField>(quickAddField).controller!.text;

    Future<void> type(App app, String text) async {
      await app.tester.enterText(quickAddField, text);
      await app.pause();
    }

    Future<void> reopenQuick(App app) async {
      await openQuickAdd(app.tester);
      await app.pause();
    }

    Future<void> closePanel(App app) async {
      await closeQuickAddWithEsc(app.tester);
      await app.pause();
    }

    for (final (name, leave) in <(String, Future<void> Function(App))>[
      (
        '세션이 끊김 (로그인 화면에서 앱이 닫힘)',
        (app) async {
          app.bed.auth.signOutRemotely();
          await settle(app.tester, rounds: 12);
        },
      ),
      ('가려짐', hide),
      ('창을 닫음', closePanel),
      (
        '저장이 늦는 사이 (보낸 글)',
        (app) async {
          app.arm(Why.ok);
          await sendQuickAdd(app.tester);
        },
      ),
    ]) {
      testWidgets('$name → 앱이 죽음 → 다시 열면 칸에 있다', (tester) async {
        final app = await openQuick(tester);
        await type(app, '장보기');
        await leave(app);
        await app.pause();
        await dieAndRestart(app);
        await reopenQuick(app);
        expect(quickText(app), '장보기');
        await closePanel(app);
        await app.close();
      });
    }

    testWidgets('보내는 중인 글이 치던 글 안에 들어 있어도 둘 다 남는다', (tester) async {
      final app = await openQuick(tester);
      await type(app, '우유');
      app.arm(Why.ok); // 풀지 않는다
      await sendQuickAdd(tester);
      await type(app, '우유 두 팩');
      await hide(app);
      await app.pause();
      await dieAndRestart(app);
      await reopenQuick(app);
      expect(quickText(app), '우유 우유 두 팩');
      await closePanel(app);
      await app.close();
    });

    testWidgets('만들어진 글과 지운 글은 되살리지 않는다', (tester) async {
      final app = await openQuick(tester);
      await type(app, '장보기');
      await hide(app);
      await show(app);
      await sendQuickAdd(tester);
      await app.pause();
      await type(app, '지울 글');
      await hide(app);
      await show(app);
      await type(app, '');
      await dieAndRestart(app);
      await reopenQuick(app);
      expect(quickText(app), '');
      await closePanel(app);
      await app.close();
    });

    testWidgets('스스로 로그아웃하면 지운다: 늦게 온 실패도 다시 적지 않는다', (tester) async {
      final app = await openQuick(tester);
      await type(app, '치던 글');
      await hide(app);
      await show(app);
      final gate = app.arm(Why.disk);
      await sendQuickAdd(tester);
      final session = ProviderScope.containerOf(
        tester.element(find.byType(FloatingActionButton, skipOffstage: false)),
      ).read(syncSessionProvider);
      session.eraseTypedText();
      app.bed.auth.signOutRemotely();
      await settle(tester, rounds: 12);
      gate.complete();
      await app.pause();
      await dieAndRestart(app);
      await reopenQuick(app);
      expect(quickText(app), '');
      await closePanel(app);
      await app.close();
    });
  });
}
