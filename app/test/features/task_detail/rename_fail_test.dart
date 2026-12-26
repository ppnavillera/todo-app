import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/screen_strings.dart' as str;
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/sync_harness.dart';

/// 항목 제목을 고친 것의 저장이 실패할 때 (spec §5.5, 3C 재검수 E1 과 같은 모양: 초안을 먼저 꺼내고 저장한다).
/// 친 제목은 칸·행·보관함 가운데 어딘가에 남는다.

/// 다음 트랜잭션 하나를 문 앞에 세우고 저장소 오류를 낸다.
class GateStore extends DriftLocalStore {
  GateStore(super.db);
  Completer<void>? gate;

  @override
  Future<T> transaction<T>(Future<T> Function() action) async {
    final g = gate;
    if (g == null) {
      return super.transaction(action);
    }
    gate = null;
    await g.future;
    throw StateError('disk');
  }
}

const typed = '두유 두 팩';

enum How { enter, blur, close, otherTask, child, hidden, sessionEnd }

const howName = {
  How.enter: 'Enter',
  How.blur: '칸 벗어남',
  How.close: '닫기',
  How.otherTask: '다른 할 일',
  How.child: '하위 할 일로',
  How.hidden: '앱이 뒤로',
  How.sessionEnd: '세션 끝',
};

void main() {
  late GateStore store;
  late File file;
  late AppTestBed bed;
  final notices = <SyncNoticeKind>[];

  GateStore openStore() => GateStore(AppDatabase(NativeDatabase(file)));

  Future<void> pause(WidgetTester tester) async {
    await settle(tester, rounds: 8);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester, rounds: 8);
  }

  Future<void> start(WidgetTester tester) async {
    final dir = Directory.systemTemp.createTempSync('rename-fail');
    addTearDown(() => dir.deleteSync(recursive: true));
    file = File('${dir.path}/db.sqlite');
    store = openStore();
    notices.clear();
    bed = await openChecklistApp(
      tester,
      size: const Size(1400, 900),
      store: store,
      seed: (bed) {
        seedChecklistTask(bed, 'c1', '준비물', ['우유', '빵']);
        seedChecklistTask(bed, 'c2', '작은 것', ['못']);
        bed.harness.remote.serverTaskById('c2')!['parent_id'] = 'c1';
      },
    );
    await openRow(tester, '준비물');
    bed.harness.engine.notices.listen((n) => notices.add(n.kind));
  }

  Future<void> type(WidgetTester tester, Finder field, String text) async {
    await tester.tap(field);
    await tester.pump();
    await tester.enterText(field, text);
    await tester.pump();
    await settle(tester);
  }

  Future<void> lifecycle(WidgetTester tester, AppLifecycleState state) async {
    tester.binding.handleAppLifecycleStateChanged(state);
    await tester.pump();
  }

  Future<void> leave(WidgetTester tester, How how) async {
    switch (how) {
      case How.enter:
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();
      case How.blur:
        await tester.tap(detailBodyField);
        await tester.pump();
      case How.close:
        await pressEscape(tester);
      case How.otherTask:
        await tester.tap(semantics('책 반납 열기'));
        await settle(tester);
      case How.child:
        await tester.ensureVisible(semantics('하위 작은 것 열기'));
        await tester.tap(semantics('하위 작은 것 열기'));
        await settle(tester);
      case How.hidden:
        await lifecycle(tester, AppLifecycleState.inactive);
        await lifecycle(tester, AppLifecycleState.hidden);
      case How.sessionEnd:
        bed.auth.signOutRemotely();
        await settle(tester, rounds: 8);
    }
  }

  Future<void> signInAgain(WidgetTester tester) async {
    final old = bed.harness;
    var made = 0;
    store = openStore();
    bed.harness = SyncHarness.create(
      store: store,
      remote: old.remote,
      clock: old.clock,
      scheduler: old.scheduler,
      newId: () => 'again-${++made}',
    );
    await tester.runAsync(
      () => bed.auth.signIn(email: 'a@example.com', password: 'x'),
    );
    await settle(tester, rounds: 20);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester, rounds: 12);
  }

  Future<List<String>> titles(WidgetTester tester) async =>
      (await tester.runAsync(
        () async => [
          for (final row in await store.allRows('checklist_items'))
            if (row['task_id'] == 'c1' && row['deleted_at'] == null)
              '${row['title']}',
        ],
      ))!;

  Future<List<String>> held(WidgetTester tester) async =>
      (await tester.runAsync(
        () async => [
          for (final e in await store.queueEntries())
            if (e.status == queueHeld)
              '${(e.payload['held']! as Map)['title']}',
        ],
      ))!;

  for (final how in How.values) {
    testWidgets('§5.5 고친 항목 제목의 저장이 실패해도 남는다 · ${howName[how]}', (
      tester,
    ) async {
      await start(tester);
      await type(tester, itemFields.first, typed);
      final gate = Completer<void>();
      store.gate = gate;
      await leave(tester, how);
      await tester.pump(const Duration(milliseconds: 100));
      gate.complete();
      await pause(tester);
      expect(tester.takeException(), isNull);
      final staying = how == How.enter || how == How.blur || how == How.hidden;
      if (staying) {
        // 칸에 남고, 닫으면 다시 저장한다.
        expect(
          tester.widget<TextField>(itemFields.first).controller!.text,
          typed,
        );
        // 가려진 동안에는 그리지 않는다: 돌아온 뒤에 본다.
        if (how == How.hidden) {
          await lifecycle(tester, AppLifecycleState.inactive);
          await lifecycle(tester, AppLifecycleState.resumed);
          await tester.pump();
        }
        expect(find.text(str.saveFailedNotice), findsOneWidget);
        await pressEscape(tester);
        await pause(tester);
        expect(await titles(tester), [typed, '빵']);
      } else {
        if (how == How.sessionEnd) {
          await signInAgain(tester);
        }
        expect(await held(tester), [typed]);
      }
      await closeApp(tester, bed);
    });
  }

  testWidgets('§5.5 닫을 때 제목 저장이 실패해도 「항목 추가」 글은 더하고 제목은 보관한다', (tester) async {
    await start(tester);
    await type(tester, itemFields.last, '달걀');
    await type(tester, itemFields.first, typed);
    final gate = Completer<void>();
    store.gate = gate;
    await pressEscape(tester);
    gate.complete();
    await pause(tester);
    expect(tester.takeException(), isNull);
    expect(await titles(tester), ['우유', '빵', '달걀']);
    expect(await held(tester), [typed]);
    await closeApp(tester, bed);
  });
}
