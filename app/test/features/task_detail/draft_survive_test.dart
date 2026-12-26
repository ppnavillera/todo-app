import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app.dart';
import 'package:todo_app/app/app_services.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/remote/remote.dart' show JsonRow;
import 'package:todo_app/features/task_detail/task_detail_view.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/quick_add_steps.dart';
import '../../support/sync_harness.dart';
import 'add_enter_leave_test.dart' show App, GateStore, Why;

/// 적어 둔 글의 읽기를 늦추는 저장소: 앱을 켠 직후, 읽기 전에 화면을 만지는 경우를 만든다.
class SlowDraftStore extends GateStore {
  SlowDraftStore(super.db);

  final hold = Completer<void>();

  /// 읽은 직후에 한 번 부른다 (읽기 뒤의 쓰기 앞에 다른 일이 DB 를 잡는 경우).
  void Function()? afterRead;

  @override
  Future<Map<String, JsonRow>> drafts() async {
    await hold.future;
    final rows = await super.drafts();
    afterRead?.call();
    afterRead = null;
    return rows;
  }
}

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
  Future<void> dieAndRestart(
    App app, {
    GateStore Function(AppDatabase db) open = GateStore.new,
  }) async {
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
    final store = open(AppDatabase(NativeDatabase(app.file)));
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

    testWidgets('세션이 끝날 때 열린 창의 글을 창이 닫히기 전에 적는다', (tester) async {
      final app = await openQuick(tester);
      await type(app, '치던 글');
      final session = ProviderScope.containerOf(
        tester.element(find.byType(FloatingActionButton, skipOffstage: false)),
      ).read(syncSessionProvider);
      expect((await tester.runAsync(app.store.drafts))!, isEmpty);
      session.end();
      await app.pause();
      expect(quickAddField, findsOneWidget, reason: '창은 아직 닫히지 않았다');
      expect((await tester.runAsync(app.store.drafts))!['quick:general'], {
        'text': '치던 글',
      });
      await dieAndRestart(app);
      await reopenQuick(app);
      expect(quickText(app), '치던 글');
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

  group('§5.7 앱을 켠 직후, 적어 둔 글을 읽기 전에 연 빠른 추가', () {
    String quickText(App app) =>
        app.tester.widget<TextField>(quickAddField).controller!.text;

    Future<void> type(App app, String text) async {
      await app.tester.enterText(quickAddField, text);
      await app.pause();
    }

    Future<void> openPanel(App app) async {
      await openQuickAdd(app.tester);
      await app.pause();
    }

    Future<void> closePanel(App app) async {
      await closeQuickAddWithEsc(app.tester);
      await app.pause();
    }

    /// 빠른 추가에 「지난 글」을 남기고 앱이 죽은 뒤, 읽기가 멈춘 채로 다시 뜬다.
    Future<(App, SlowDraftStore)> restarted(WidgetTester tester) async {
      final app = await start(tester);
      await pressEscape(tester);
      await app.pause();
      await openPanel(app);
      await type(app, '지난 글');
      await hide(app);
      await app.pause();
      late SlowDraftStore store;
      await dieAndRestart(app, open: (db) => store = SlowDraftStore(db));
      return (app, store);
    }

    Future<void> release(App app, SlowDraftStore store) async {
      store.hold.complete();
      await app.pause();
    }

    /// 다시 열어 칸을 보고, 한 번 더 앱이 죽어도 같은지 본다.
    Future<void> expectKept(App app, String text) async {
      await openPanel(app);
      expect(quickText(app), text);
      await closePanel(app);
      await dieAndRestart(app);
      await openPanel(app);
      expect(quickText(app), text);
      await closePanel(app);
    }

    for (final (name, act, kept)
        in <(String, Future<void> Function(App), String)>[
          ('열었다 그대로 닫음', (app) async {}, '지난 글'),
          ('치고 닫음', (app) => type(app, '새 글'), '지난 글 새 글'),
          (
            '쳤다 지우고 닫음',
            (app) async {
              await type(app, '새 글');
              await type(app, '');
            },
            '지난 글',
          ),
        ]) {
      testWidgets('$name → 읽기가 끝남: 지난 글이 남는다', (tester) async {
        final (app, store) = await restarted(tester);
        await openPanel(app);
        await act(app);
        await closePanel(app);
        await release(app, store);
        await expectKept(app, kept);
        await app.close();
      });
    }

    testWidgets('읽기 전에 보낸 것은 하나만 생기고 지난 글은 칸에 남는다', (tester) async {
      final (app, store) = await restarted(tester);
      await openPanel(app);
      await type(app, '새 글');
      await sendQuickAdd(tester);
      await app.pause();
      await release(app, store);
      expect(quickText(app), '지난 글');
      await closePanel(app);
      await expectKept(app, '지난 글');
      expect(
        app.bed.harness.remote.insertedPayloads.map((row) => row['title']),
        ['새 글'],
      );
      await app.close();
    });

    testWidgets('창이 열린 채 읽기가 끝나면 칸 앞에 들어온다', (tester) async {
      final (app, store) = await restarted(tester);
      await openPanel(app);
      await type(app, '새 글');
      await release(app, store);
      expect(quickText(app), '지난 글 새 글');
      await closePanel(app);
      await expectKept(app, '지난 글 새 글');
      await app.close();
    });

    testWidgets('읽은 직후 다른 일이 DB 를 잡아도 열린 칸에 들어온다', (tester) async {
      final (app, store) = await restarted(tester);
      await openPanel(app);
      final busy = Completer<void>();
      store.afterRead = () {
        unawaited(store.transaction(() => busy.future));
      };
      await release(app, store);
      expect(quickText(app), '지난 글');
      busy.complete();
      await app.pause();
      await closePanel(app);
      await expectKept(app, '지난 글');
      await app.close();
    });
  });

  group('§5.5 앱을 켠 직후, 적어 둔 글을 읽기 전에 연 「항목 추가」', () {
    /// 항목 19개인 할 일에 「계란」을 남기고 앱이 죽은 뒤, 읽기가 멈춘 채로 다시 떠 그 상세를 연다.
    Future<(App, SlowDraftStore)> restarted(WidgetTester tester) async {
      final app = await start(tester, items: 19);
      await app.type('계란');
      await hide(app);
      await app.pause();
      late SlowDraftStore store;
      await dieAndRestart(app, open: (db) => store = SlowDraftStore(db));
      await reopenList(app);
      expect(app.fieldText, '', reason: '아직 읽지 못했다');
      return (app, store);
    }

    Future<void> release(App app, SlowDraftStore store) async {
      store.hold.complete();
      await app.pause();
    }

    Future<void> leave(App app) async {
      await pressEscape(app.tester);
      await app.pause();
    }

    Future<void> expectKept(App app, String text) async {
      expect(app.fieldText, text);
      await dieAndRestart(app);
      await reopenList(app);
      expect(app.fieldText, text);
      expect(await titles(app), hasLength(19));
    }

    for (final (name, act, kept)
        in <(String, Future<void> Function(App), String)>[
          ('그대로', (app) async {}, '계란'),
          ('치던 중', (app) => app.type('우유'), '계란 우유'),
          (
            'Enter',
            (app) async {
              await app.type('우유');
              await app.enter();
              await app.pause();
            },
            '계란 우유',
          ),
          (
            '쳤다 지움',
            (app) async {
              await app.type('우유');
              await app.type('');
              await app.pause();
            },
            '계란',
          ),
        ]) {
      testWidgets('$name → 상세를 연 채 읽기가 끝남: 칸에 합쳐 들어온다', (tester) async {
        final (app, store) = await restarted(tester);
        await act(app);
        await release(app, store);
        await expectKept(app, kept);
        await app.close();
      });

      testWidgets('$name → 나간 뒤에 읽기가 끝남: 다시 열면 칸에 있다', (tester) async {
        final (app, store) = await restarted(tester);
        await act(app);
        await leave(app);
        await release(app, store);
        await reopenList(app);
        await expectKept(app, kept);
        await app.close();
      });
    }
  });
}
