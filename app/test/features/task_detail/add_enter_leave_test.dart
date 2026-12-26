import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/screen_strings.dart' as str;
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_notice.dart';
import 'package:todo_app/features/quick_date/date_sheet.dart';
import 'package:todo_app/features/task_detail/checklist_section.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/fake_journal_storage.dart';
import '../../support/sync_harness.dart';

/// 「항목 추가」에 Enter 를 친 직후 떠나고 더하기가 실패할 때 (spec §5.5, 3C 재검수 E1, 사람 결정 2026-12-24).
/// Enter 없이 치다가 떠났는데 더하기가 실패하는 것(S18·P3)과 같게 끝나야 한다. 같은 표를 두 방식으로 돌린다.

/// 다음 트랜잭션 하나를 문 앞에 세워 「더하는 중」을 만든다. 풀 때 [before] 를 하고, [fail] 이면 저장소 오류를 낸다.
class GateStore extends DriftLocalStore {
  GateStore(super.db);
  Completer<void>? gate;
  Future<void> Function()? before;
  bool fail = false;

  /// 문을 지난 뒤의 첫 `plan_limits` 읽기를 세운다 (한도 문구를 읽는 중).
  Completer<void>? readGate;
  bool _holdRead = false;

  @override
  Future<T> transaction<T>(Future<T> Function() action) async {
    final g = gate;
    if (g == null) {
      return super.transaction(action);
    }
    gate = null;
    await g.future;
    await before?.call();
    before = null;
    if (fail) {
      fail = false;
      throw StateError('disk');
    }
    final result = await super.transaction(action);
    _holdRead = readGate != null;
    return result;
  }

  @override
  Future<JsonRow?> getRow(String table, String id) async {
    final g = readGate;
    if (_holdRead && g != null && table == 'plan_limits') {
      _holdRead = false;
      await g.future;
    }
    return super.getRow(table, id);
  }
}

const typed = '달걀 한 판';

enum Why { ok, limit, textMode, trash, disk }

enum Leave { close, otherTask, child, hidden, sessionEnd, reopen }

const whyName = {
  Why.ok: '느린 성공',
  Why.limit: '무료 한도',
  Why.textMode: '글 모드로 바뀜',
  Why.trash: '휴지통',
  Why.disk: '저장소 오류',
};

const leaveName = {
  Leave.close: '닫기',
  Leave.otherTask: '다른 할 일',
  Leave.child: '하위 할 일로',
  Leave.hidden: '앱이 뒤로',
  Leave.sessionEnd: '세션 끝',
  Leave.reopen: '닫고 다시 열기',
};

class App {
  App(this.tester, {required this.web});

  final WidgetTester tester;
  final bool web;
  final JournalDisk disk = JournalDisk();
  late final File file;
  late AppTestBed bed;
  late GateStore store;
  final List<SyncNoticeKind> notices = [];

  GateStore _open() => GateStore(AppDatabase(NativeDatabase(file)));

  Future<void> start({int items = 2, Size size = const Size(1400, 900)}) async {
    final dir = Directory.systemTemp.createTempSync('add-enter');
    addTearDown(() => dir.deleteSync(recursive: true));
    file = File('${dir.path}/db.sqlite');
    store = _open();
    bed = await openChecklistApp(
      tester,
      size: size,
      store: store,
      seed: (bed) {
        if (web) {
          bed.openJournal = disk.open;
        }
        seedChecklistTask(bed, 'c1', '준비물', [
          for (var i = 0; i < items; i++) '항목$i',
        ]);
        seedChecklistTask(bed, 'c2', '작은 것', ['못']);
        bed.harness.remote.serverTaskById('c2')!['parent_id'] = 'c1';
      },
    );
    await openRow(tester, '준비물');
    bed.harness.engine.notices.listen((n) => notices.add(n.kind));
  }

  Finder get addField => itemFields.last;

  String get fieldText => itemFields.evaluate().isEmpty
      ? ''
      : tester.widget<TextField>(addField).controller!.text;

  Future<void> pause() async {
    await settle(tester, rounds: 8);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester, rounds: 8);
  }

  Future<void> type(String text) async {
    await tester.ensureVisible(addField);
    await tester.pump();
    await tester.tap(addField);
    await tester.pump();
    await tester.enterText(addField, text);
    await tester.pump();
    await settle(tester);
  }

  Completer<void> arm(Why why) {
    final gate = Completer<void>();
    store
      ..gate = gate
      ..fail = why == Why.disk;
    final current = store;
    store.before = switch (why) {
      Why.textMode => () async {
        final row = (await current.getRow('tasks', 'c1'))!;
        await current.putRow('tasks', {...row, 'kind': 'text'});
      },
      Why.trash => () async {
        final row = (await current.getRow('tasks', 'c1'))!;
        await current.putRow('tasks', {
          ...row,
          'deleted_at': '2026-11-10T09:00:00.000000Z',
        });
      },
      _ => null,
    };
    return gate;
  }

  Future<void> enter() async {
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
  }

  Future<void> signInAgain() async {
    final old = bed.harness;
    var made = 0;
    store = _open();
    bed.harness = SyncHarness.create(
      store: store,
      remote: old.remote,
      clock: old.clock,
      scheduler: old.scheduler,
      newId: () => 'again-${++made}',
    );
    bed.harness.engine.notices.listen((n) => notices.add(n.kind));
    await tester.runAsync(
      () => bed.auth.signIn(email: 'a@example.com', password: 'x'),
    );
    await settle(tester, rounds: 20);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester, rounds: 12);
  }

  Future<void> lifecycle(AppLifecycleState state) async {
    tester.binding.handleAppLifecycleStateChanged(state);
    await tester.pump();
  }

  Future<void> leave(Leave how) async {
    switch (how) {
      case Leave.close:
        await pressEscape(tester);
      case Leave.otherTask:
        await tester.tap(semantics('책 반납 열기'));
        await settle(tester);
      case Leave.child:
        await tester.ensureVisible(semantics('하위 작은 것 열기'));
        await tester.tap(semantics('하위 작은 것 열기'));
        await settle(tester);
      case Leave.hidden:
        await lifecycle(AppLifecycleState.inactive);
        await lifecycle(AppLifecycleState.hidden);
      case Leave.sessionEnd:
        bed.auth.signOutRemotely();
        await settle(tester, rounds: 8);
      case Leave.reopen:
        await pressEscape(tester);
        await openRow(tester, '준비물');
    }
  }

  Future<({int rows, int held})> counts() async {
    var rows = 0;
    var held = 0;
    await tester.runAsync(() async {
      for (final row in await store.allRows('checklist_items')) {
        if (row['title'] == typed) {
          rows++;
        }
      }
      for (final e in await store.queueEntries()) {
        if (e.status == queueHeld && '${e.payload['held']}'.contains(typed)) {
          held++;
        }
      }
    });
    return (rows: rows, held: held);
  }

  /// `c1` 을 다시 열었을 때(이미 `c1` 을 보고 있으면 그 칸) 「항목 추가」 칸에 친 글이 있는가.
  Future<bool> inField({required bool viewing}) async {
    if (!viewing) {
      if (detailRoot.evaluate().isNotEmpty) {
        await pressEscape(tester);
        await pressEscape(tester);
        await pause();
      }
      await openRow(tester, '준비물');
      await pause();
    }
    return fieldText == typed;
  }

  Future<void> close() => closeApp(tester, bed);
}

/// 끝난 모양: 항목 행 수, 보관 수, 그 할 일의 「항목 추가」 칸에 남았는가.
typedef End = ({int rows, int held, bool field});

End expected(Why why, {required bool web, required Leave leave}) {
  // 웹에서 세션이 끝난 뒤의 저장소 오류는 치던 글 기록이 다음 묶음에서 더한다.
  if (web && why == Why.disk && leave == Leave.sessionEnd) {
    return (rows: 1, held: 0, field: false);
  }
  return switch (why) {
    Why.ok => (rows: 1, held: 0, field: false),
    Why.limit || Why.disk => (rows: 0, held: 0, field: true),
    Why.textMode || Why.trash => (rows: 0, held: 1, field: false),
  };
}

void main() {
  for (final web in [false, true]) {
    final platform = web ? '웹' : '안드로이드';
    for (final why in Why.values) {
      for (final leave in Leave.values) {
        for (final enter in [true, false]) {
          final name =
              '§5.5 E1 ${enter ? 'Enter 직후' : 'Enter 없이'} ${leaveName[leave]} · '
              '${whyName[why]} · $platform';
          testWidgets(name, (tester) async {
            // Enter 없이 떠나는 길에서 「다시 열기」는 더하기가 끝나기 전에 새 상세를 여는 것이라 같은 표를 쓴다.
            final app = App(tester, web: web);
            await app.start(items: why == Why.limit ? 19 : 2);
            await app.type(typed);
            final gate = app.arm(why);
            if (enter) {
              await app.enter();
            }
            await app.leave(leave);
            await tester.pump(const Duration(milliseconds: 100));
            gate.complete();
            await app.pause();
            if (leave == Leave.sessionEnd) {
              await app.signInAgain();
              await app.pause();
            }
            expect(tester.takeException(), isNull);
            final before = await app.counts();
            var field = false;
            if (why != Why.trash) {
              // 하위 할 일에서는 「상세 뒤로」로 돌아온 칸을 본다.
              if (leave == Leave.child) {
                await tester.tap(semantics('상세 뒤로'));
                await app.pause();
              }
              field = await app.inField(
                viewing: leave == Leave.hidden || leave == Leave.child,
              );
            }
            final want = expected(why, web: web, leave: leave);
            expect(
              (rows: before.rows, held: before.held, field: field),
              want,
              reason: '안내 ${app.notices}',
            );
            if (why == Why.limit || why == Why.textMode || why == Why.trash) {
              expect(app.notices, isNotEmpty);
            }
            if (leave == Leave.hidden) {
              await app.lifecycle(AppLifecycleState.inactive);
              await app.lifecycle(AppLifecycleState.resumed);
            }
            await app.close();
          });
        }
      }
    }
  }

  // 웹: 고친 뒤에도 친 글 기록과 보관함·칸에 두 번 살아나지 않는다 (새로 고침 = 새 페이지).
  for (final why in Why.values) {
    testWidgets(
      '§5.2 Q176 E1 Enter 직후 닫기 · ${whyName[why]} · 새로 고친 뒤에도 한 곳에만 있다',
      (tester) async {
        final app = App(tester, web: true);
        await app.start(items: why == Why.limit ? 19 : 2);
        await app.type(typed);
        final gate = app.arm(why);
        await app.enter();
        await app.leave(Leave.close);
        gate.complete();
        await app.pause();

        // 페이지를 새로 고친다: 화면과 메모리는 없어지고 DB 파일과 브라우저 저장소만 남는다.
        app.disk.alive.clear();
        app.bed.auth.signOutRemotely();
        await settle(tester, rounds: 12);
        await app.signInAgain();
        await app.pause();
        final end = await app.counts();
        final field = why != Why.trash && await app.inField(viewing: false);
        final places = end.rows + end.held + (field ? 1 : 0);
        expect(places, 1, reason: '행 ${end.rows} 보관 ${end.held} 칸 $field');
        await app.close();
      },
    );
  }

  group('§5.5 E1 Enter 더하기의 그 밖의 가장자리', () {
    for (final web in [false, true]) {
      final platform = web ? '웹' : '안드로이드';

      testWidgets('머문 채 저장소 오류: 글이 칸에 남고 안내가 뜬다. 닫아도 남는다 · $platform', (
        tester,
      ) async {
        final app = App(tester, web: web);
        await app.start();
        await app.type(typed);
        final gate = app.arm(Why.disk);
        await app.enter();
        gate.complete();
        await settle(tester, rounds: 12);
        expect(tester.takeException(), isNull);
        expect(app.fieldText, typed);
        expect(find.text(str.saveFailedNotice), findsOneWidget);
        await app.pause();
        await pressEscape(tester);
        await app.pause();
        final end = await app.counts();
        final field = await app.inField(viewing: false);
        expect(end.rows + (field ? 1 : 0), 1);
        await app.close();
      });

      testWidgets('한도 문구를 읽는 사이 닫아도 글이 남는다 · $platform', (tester) async {
        final app = App(tester, web: web);
        await app.start(items: 19);
        await app.type(typed);
        final gate = app.arm(Why.limit);
        final read = Completer<void>();
        app.store.readGate = read;
        await app.enter();
        gate.complete();
        await settle(tester);
        await pressEscape(tester);
        read.complete();
        await app.pause();
        expect(tester.takeException(), isNull);
        expect(await app.inField(viewing: false), isTrue);
        await app.close();
      });

      /// 남은 글마다 칸(다시 열어 본다)·보관 가운데 정확히 한 곳에 있다.
      Future<void> expectBoth(App app, WidgetTester tester) async {
        await openRow(tester, '준비물');
        await app.pause();
        final shown = app.fieldText;
        final held = <String>[];
        await tester.runAsync(() async {
          for (final e in await app.store.queueEntries()) {
            if (e.status == queueHeld) {
              held.add('${(e.payload['held']! as Map)['title']}');
            }
          }
        });
        for (final text in [typed, '두유 세 팩']) {
          expect(
            held.where((h) => h == text).length + (shown == text ? 1 : 0),
            1,
            reason: '$text · 칸 $shown · 보관 $held',
          );
        }
      }

      for (final (name, back) in [
        ('닫고 다시 열어', Leave.close),
        ('다른 할 일에 갔다 돌아와', Leave.otherTask),
      ]) {
        testWidgets('$name 새 글을 치는 사이 앞 더하기가 실패해도 두 글이 모두 남는다 · $platform', (
          tester,
        ) async {
          final app = App(tester, web: web);
          await app.start(items: 19);
          await app.type(typed);
          final gate = app.arm(Why.limit);
          await app.enter();
          await app.leave(back);
          await openRow(tester, '준비물');
          await app.type('두유 세 팩');
          gate.complete();
          await app.pause();
          expect(app.fieldText, '두유 세 팩');
          expect(app.notices, isNotEmpty);
          await pressEscape(tester);
          await app.pause();
          await expectBoth(app, tester);
          await app.close();
        });
      }

      testWidgets('두 글을 Enter 로 보내고 닫았는데 둘 다 실패해도 둘 다 남는다 · $platform', (
        tester,
      ) async {
        final app = App(tester, web: web);
        await app.start(items: 19);
        await app.type(typed);
        final gate = app.arm(Why.limit);
        await app.enter();
        await app.type('두유 세 팩');
        await app.enter();
        await pressEscape(tester);
        gate.complete();
        await app.pause();
        await expectBoth(app, tester);
        await app.close();
      });

      testWidgets('Enter 직후 「텍스트로」: 한도에 걸리면 모드를 바꾸지 않는다 · $platform', (
        tester,
      ) async {
        final app = App(tester, web: web);
        await app.start(items: 19);
        await app.type(typed);
        final gate = app.arm(Why.limit);
        await app.enter();
        await tester.tap(semantics('텍스트로 변환'));
        await tester.pump();
        gate.complete();
        await app.pause();
        expect(
          app.bed.harness.remote.serverTaskById('c1')!['kind'],
          'checklist',
        );
        expect(app.fieldText, typed);
        await app.close();
      });
    }

    // 합친 뒤의 겹침(E1 × 5A 날짜 창): 날짜 창이 열린 채 할 일이 영구 삭제되면 상세가 그 창까지 닫는다. 그때 더하던
    // 글은 보관해야 한다 (00 §8.3).
    for (final web in [false, true]) {
      for (final (frame, size) in [
        ('아래 시트', const Size(500, 900)),
        ('가운데 팝업', const Size(800, 900)),
        ('오른쪽 패널', const Size(1400, 900)),
      ]) {
        testWidgets(
          '00 §8.3 Enter 로 더하는 중 날짜 창이 열린 채 영구 삭제되면 글을 보관한다 · $frame · ${web ? '웹' : '안드로이드'}',
          (tester) async {
            final app = App(tester, web: web);
            await app.start(size: size);
            await app.type(typed);
            final gate = app.arm(Why.ok);
            await app.enter();
            await tester.ensureVisible(semantics(str.detailDatePlaceholder));
            await tester.pump(const Duration(milliseconds: 500));
            await tester.tap(semantics(str.detailDatePlaceholder));
            await settle(tester);
            await tester.pump(const Duration(milliseconds: 500));
            await settle(tester);
            expect(find.byType(DateSheet), findsOneWidget);

            await tester.runAsync(() => app.store.deleteRow('tasks', 'c1'));
            await settle(tester);
            await tester.pump(const Duration(milliseconds: 500));
            await settle(tester);
            gate.complete();
            await app.pause();

            expect(tester.takeException(), isNull);
            final end = await app.counts();
            expect((rows: end.rows, held: end.held), (rows: 0, held: 1));
            expect(app.notices, isNotEmpty);
            await app.close();
          },
        );
      }
    }

    testWidgets('onAdd 가 예외를 던져도 친 글을 내버리지 않는다', (tester) async {
      final drafts = ChecklistDrafts();
      await tester.pumpWidget(
        MaterialApp(
          home: Material(
            child: ChecklistSection(
              drafts: drafts,
              items: const [],
              onToggle: (_, _) {},
              onRename: (_, _, _) {},
              onAdd: (_) async => throw StateError('disk'),
              formatter: TextInputFormatter.withFunction((_, next) => next),
            ),
          ),
        ),
      );
      await tester.tap(find.byType(TextField));
      await tester.enterText(find.byType(TextField), typed);
      drafts.add = typed;
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(drafts.add, typed);
    });
  });
}
