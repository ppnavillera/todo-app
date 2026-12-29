import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/screen_strings.dart' as str;
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';
import 'package:todo_app/data/remote/remote.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/menu_steps.dart';
import '../../support/swipe_steps.dart';
import '../../support/sync_harness.dart';

/// 상세 ⋮ 「삭제」·「계획 취소」 (6A D20, A8·A9·A103~A105, §5.11.6·§5.11.7, 00 §8.3).
const _limit = RemoteException(status: 422, message: 'LIMIT_EXCEEDED');

/// [broken] 이 제목인 행은 로컬에 쓰지 못한다 (그 글의 저장만 실패).
class _FailingStore extends DriftLocalStore {
  _FailingStore() : super(AppDatabase(NativeDatabase.memory()));

  String? broken;

  /// 참이면 트랜잭션이 모두 실패한다.
  bool dead = false;

  @override
  Future<T> transaction<T>(Future<T> Function() action) => dead
      ? Future<T>.error(StateError('disk'))
      : super.transaction(action);

  @override
  Future<void> putRow(String table, JsonRow row) {
    if (broken != null &&
        (row['title'] == broken || row['content'] == broken)) {
      return Future<void>.error(StateError('disk'));
    }
    return super.putRow(table, row);
  }
}

Future<void> _press(WidgetTester tester, String label) async {
  await tester.tap(semantics(label));
  await settle(tester, rounds: 10);
  await tester.pump(const Duration(milliseconds: 500));
  await settle(tester, rounds: 10);
}

Future<void> _later(WidgetTester tester) async {
  await settle(tester, rounds: 10);
  await tester.pump(const Duration(milliseconds: 500));
  await settle(tester, rounds: 10);
}

Future<void> _menu(WidgetTester tester, String label) async {
  await _press(tester, str.a11yDetailMore);
  await _press(tester, label);
}

Future<void> _type(WidgetTester tester, Finder field, String text) async {
  await tester.tap(field);
  await tester.pump();
  await tester.enterText(field, text);
  await tester.pump();
}

Map<String, Object?> _server(AppTestBed bed, String id) =>
    bed.harness.remote.serverTaskById(id)!;

void main() {
  Future<AppTestBed> open(WidgetTester tester) => openChecklistApp(
    tester,
    seed: (bed) {
      bed.harness.remote
        ..installSetTaskStatus()
        ..installPurgeTasks();
      seedChecklistTask(bed, 'c1', '준비물', ['여권']);
    },
  );

  testWidgets('§5.11.7 A9 상세 ⋮ 「삭제」는 상세를 닫고 대기한다. 치던 글은 휴지통의 행에 있다', (
    tester,
  ) async {
    final bed = await open(tester);
    await openRow(tester, '장보기');
    await _type(tester, detailTitleField, '치던 제목');
    await _type(tester, detailBodyField, '치던 본문');
    await _menu(tester, '삭제');
    expect(detailRoot, findsNothing);
    expect(semantics('되돌리기'), findsOneWidget);
    expect(_server(bed, 't1')['deleted_at'], isNull);
    expect(_server(bed, 't1')['title'], '치던 제목');
    await advanceApp(tester, bed, undoNoticeDuration);
    expect(_server(bed, 't1')['deleted_at'], isNotNull);
    expect(_server(bed, 't1')['title'], '치던 제목');
    expect(_server(bed, 't1')['content'], '치던 본문');
    expect(find.textContaining('다른 기기에서'), findsNothing);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 A103 「항목 추가」에 친 글이 있는 채 삭제하고 ↶ 하면 항목이 있다', (
    tester,
  ) async {
    final bed = await open(tester);
    await openRow(tester, '준비물');
    await _type(tester, itemFields.last, '치약');
    await _menu(tester, '삭제');
    expect(detailRoot, findsNothing);
    await _press(tester, '되돌리기');
    await openRow(tester, '준비물');
    expect(itemTitles(tester), ['여권', '치약']);
    expect(_server(bed, 'c1')['deleted_at'], isNull);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 저장이 실패하면 닫지도 지우지도 않고 친 글이 칸에 남는다 (제목)', (tester) async {
    final store = _FailingStore();
    final bed = await _openWith(tester, store);
    await openRow(tester, '장보기');
    store.broken = '친 글';
    await _type(tester, detailTitleField, '친 글');
    await _menu(tester, '삭제');
    expect(detailRoot, findsOneWidget);
    expect(semantics('되돌리기'), findsNothing);
    expect(tester.widget<TextField>(detailTitleField).controller!.text, '친 글');
    expect(find.text(str.saveFailedNotice), findsWidgets);
    await advanceApp(tester, bed, undoNoticeDuration * 2);
    expect(_server(bed, 't1')['deleted_at'], isNull);
    expect(bed.harness.remote.trashCalls, 0);
    store.broken = null;
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 「항목 추가」 글을 더하지 못하면 닫지도 지우지도 않는다', (tester) async {
    final store = _FailingStore();
    final bed = await _openWith(tester, store);
    await openRow(tester, '준비물');
    store.broken = '못 더하는 글';
    await _type(tester, itemFields.last, '못 더하는 글');
    await _menu(tester, '삭제');
    expect(detailRoot, findsOneWidget);
    expect(semantics('되돌리기'), findsNothing);
    expect(
      tester.widget<TextField>(itemFields.last).controller!.text,
      '못 더하는 글',
    );
    await advanceApp(tester, bed, undoNoticeDuration * 2);
    expect(_server(bed, 'c1')['deleted_at'], isNull);
    store.broken = null;
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 본문을 저장하지 못하면 닫지도 지우지도 않는다', (tester) async {
    final store = _FailingStore();
    final bed = await _openWith(tester, store);
    await openRow(tester, '장보기');
    store.broken = '못 쓰는 본문';
    await _type(tester, detailBodyField, '못 쓰는 본문');
    await _menu(tester, '삭제');
    expect(detailRoot, findsOneWidget);
    expect(semantics('되돌리기'), findsNothing);
    expect(
      tester.widget<TextField>(detailBodyField).controller!.text,
      '못 쓰는 본문',
    );
    await advanceApp(tester, bed, undoNoticeDuration * 2);
    expect(_server(bed, 't1')['deleted_at'], isNull);
    store.broken = null;
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 고친 항목 제목을 저장하지 못하면 닫지도 지우지도 않는다', (tester) async {
    final store = _FailingStore();
    final bed = await _openWith(tester, store);
    await openRow(tester, '준비물');
    store.broken = '못 고치는 제목';
    await _type(tester, itemFields.first, '못 고치는 제목');
    await _menu(tester, '삭제');
    expect(detailRoot, findsOneWidget);
    expect(semantics('되돌리기'), findsNothing);
    expect(itemTitles(tester), ['못 고치는 제목']);
    await advanceApp(tester, bed, undoNoticeDuration * 2);
    expect(_server(bed, 'c1')['deleted_at'], isNull);
    store.broken = null;
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 「항목 추가」 글이 한도에 걸리면 닫지도 지우지도 않는다', (tester) async {
    final bed = await openChecklistApp(
      tester,
      freeItems: 1,
      seed: (bed) => seedChecklistTask(bed, 'c1', '준비물', ['여권']),
    );
    await openRow(tester, '준비물');
    await _type(tester, itemFields.last, '넘치는 항목');
    await _menu(tester, '삭제');
    expect(detailRoot, findsOneWidget);
    expect(semantics('되돌리기'), findsNothing);
    expect(
      tester.widget<TextField>(itemFields.last).controller!.text,
      '넘치는 항목',
    );
    await advanceApp(tester, bed, undoNoticeDuration * 2);
    expect(_server(bed, 'c1')['deleted_at'], isNull);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 하위를 연 채 부모를 지우면 하위의 글을 저장하고 패널을 닫는다', (tester) async {
    final bed = await openChecklistApp(
      tester,
      size: const Size(1400, 900),
      seed: (bed) => bed.harness.remote.addTask(
        taskIn('k', SyncHarness.inboxId, title: '자식', parentId: 't1'),
      ),
    );
    await openRow(tester, '장보기');
    await tester.ensureVisible(semantics('하위 자식 열기'));
    await _press(tester, '하위 자식 열기');
    await _type(tester, detailTitleField, '치던 자식');
    await swipeDelete(tester, '장보기');
    expect(detailRoot, findsNothing);
    await advanceApp(tester, bed, undoNoticeDuration);
    expect(_server(bed, 'k')['title'], '치던 자식');
    expect(_server(bed, 'k')['deleted_at'], isNotNull);
    expect(_server(bed, 't1')['deleted_at'], isNotNull);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 전체 화면에서 지우면 닫은 뒤에 ↶ 가 뜨고 바로 확정되지 않는다', (tester) async {
    final bed = await open(tester);
    await openRow(tester, '장보기');
    await tester.drag(
      find.byKey(const Key('detail-drag-strip')),
      const Offset(0, -200),
    );
    await _later(tester);
    await _menu(tester, '삭제');
    expect(detailRoot, findsNothing);
    expect(semantics('되돌리기'), findsOneWidget);
    expect(_server(bed, 't1')['deleted_at'], isNull);
    await advanceApp(tester, bed, undoNoticeDuration);
    expect(_server(bed, 't1')['deleted_at'], isNotNull);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 확정하지 못하면 오류 줄을 보이고 할 일은 남는다', (tester) async {
    final store = _FailingStore();
    final bed = await _openWith(tester, store);
    await swipeDelete(tester, '장보기');
    store.dead = true;
    await advanceApp(tester, bed, undoNoticeDuration);
    store.dead = false;
    expect(find.text(str.saveFailedNotice), findsOneWidget);
    expect(semantics('되돌리기'), findsNothing);
    expect(semantics('장보기 열기'), findsOneWidget);
    await advanceApp(tester, bed, undoNoticeDuration);
    expect(_server(bed, 't1')['deleted_at'], isNull);
    await closeApp(tester, bed);
  });

  testWidgets('00 §8.3 A104 서버에 없는 할 일은 확인을 묻고, 지울 때 넣기를 다시 보내지 않는다', (
    tester,
  ) async {
    final bed = await open(tester);
    bed.harness.remote.insertErrors.addAll([_limit, _limit, _limit, _limit]);
    await tester.runAsync(() => bed.harness.engine.createTask('남은 글'));
    await settle(tester, rounds: 12);
    await openRow(tester, '남은 글');
    final inserts = bed.harness.remote.insertCalls;
    await _type(tester, detailTitleField, '고친 남은 글');
    await _menu(tester, '삭제');
    expect(find.text('영구 삭제'), findsOneWidget);
    await _press(tester, '취소');
    expect(detailRoot, findsOneWidget);
    expect(bed.harness.remote.insertCalls, inserts);
    await _menu(tester, '삭제');
    await _press(tester, '확인');
    expect(detailRoot, findsNothing);
    expect(semantics('되돌리기'), findsOneWidget);
    await advanceApp(tester, bed, undoNoticeDuration);
    expect(bed.harness.remote.insertCalls, inserts);
    expect(semantics('고친 남은 글 열기'), findsNothing);
    await closeApp(tester, bed);
  });

  testWidgets('§5.2 A105 빈 새 할 일의 「삭제」는 빈 할 일 정리와 같고 ↶ 가 없다', (tester) async {
    final bed = await open(tester);
    await openRow(tester, '장보기');
    await _press(tester, str.a11yDetailMore);
    await _press(tester, str.menuMore);
    await _press(tester, str.menuSaveAndAdd);
    await _menu(tester, '삭제');
    expect(detailRoot, findsNothing);
    expect(semantics('되돌리기'), findsNothing);
    await advanceApp(tester, bed, undoNoticeDuration);
    expect(bed.harness.remote.trashCalls, 0);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.6 A8 「계획 취소」는 저장한 뒤 포기하고 닫는다. ↶ 면 미완료', (tester) async {
    final bed = await open(tester);
    await openRow(tester, '장보기');
    await _type(tester, detailTitleField, '치던 제목');
    await _menu(tester, '계획 취소');
    expect(detailRoot, findsNothing);
    expect(_server(bed, 't1')['status'], 'abandoned');
    expect(_server(bed, 't1')['title'], '치던 제목');
    await _press(tester, '되돌리기');
    expect(_server(bed, 't1')['status'], 'open');
    expect(semantics('되돌리기'), findsNothing);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.6 반복 할 일의 「계획 취소」는 지금의 막음 그대로다', (tester) async {
    final bed = await openChecklistApp(
      tester,
      seed: (bed) => bed.harness.remote.addTask({
        ...taskIn('r1', SyncHarness.inboxId, title: '매일', sortOrder: 4),
        'start_local': '2026-11-10',
        'repeat_rule': 'FREQ=DAILY',
      }),
    );
    await openRow(tester, '매일');
    await _menu(tester, '계획 취소');
    expect(detailRoot, findsOneWidget);
    expect(find.text(str.repeatCompleteBlockedNotice), findsOneWidget);
    expect(_server(bed, 'r1')['status'], 'open');
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 패널에 열린 할 일을 목록에서 지우면 치던 글을 저장하고 패널을 닫는다', (
    tester,
  ) async {
    final bed = await openChecklistApp(tester, size: const Size(1400, 900));
    await openRow(tester, '장보기');
    await _type(tester, detailTitleField, '치던 제목');
    await swipeDelete(tester, '장보기');
    expect(detailRoot, findsNothing);
    expect(semantics('되돌리기'), findsOneWidget);
    await advanceApp(tester, bed, undoNoticeDuration);
    expect(_server(bed, 't1')['title'], '치던 제목');
    expect(_server(bed, 't1')['deleted_at'], isNotNull);
    await closeApp(tester, bed);
  });

  testWidgets(
    '00 §8.3 A21 패널에서 치던 글이 있는 서버에 없는 할 일을 줄에서 지우면 저장한 뒤에 영구 삭제를 묻는다',
    (tester) async {
      final bed = await openChecklistApp(
        tester,
        size: const Size(1400, 900),
        seed: (bed) => bed.harness.remote.installPurgeTasks(),
      );
      bed.harness.remote.insertErrors.addAll([_limit, _limit, _limit, _limit]);
      await tester.runAsync(() => bed.harness.engine.createTask(' '));
      await settle(tester, rounds: 12);
      await openRow(tester, ' ');
      await _type(tester, detailBodyField, '저장 전 본문');
      await swipeDelete(tester, ' ');
      expect(find.text('영구 삭제'), findsOneWidget);
      await _press(tester, '취소');
      await advanceApp(tester, bed, undoNoticeDuration * 2);
      await tester.runAsync(() async {
        final kept = (await bed.harness.localTasks()).where(
          (r) => r['content'] == '저장 전 본문',
        );
        expect(kept, hasLength(1));
      });
      await closeApp(tester, bed);
    },
  );

  testWidgets('00 §8.3 Q221 상세에서 지운 것을 남이 복원한 뒤 친 글은 저장된다', (tester) async {
    final bed = await open(tester);
    await openRow(tester, '장보기');
    await _menu(tester, '삭제');
    await advanceApp(tester, bed, undoNoticeDuration);
    final row = _server(bed, 't1');
    row
      ..['deleted_at'] = null
      ..['version'] = (row['version']! as int) + 1
      ..['changed_at'] = bed.harness.remote.nowText;
    await tester.runAsync(() => bed.harness.engine.pull());
    await settle(tester, rounds: 10);
    await openRow(tester, '장보기');
    await _type(tester, detailTitleField, '복원 뒤 글');
    await pressEscape(tester);
    await settle(tester, rounds: 10);
    expect(_server(bed, 't1')['title'], '복원 뒤 글');
    expect(_server(bed, 't1')['deleted_at'], isNull);
    await closeApp(tester, bed);
  });
}

Future<AppTestBed> _openWith(WidgetTester tester, _FailingStore store) =>
    openChecklistApp(
      tester,
      store: store,
      seed: (bed) => seedChecklistTask(bed, 'c1', '준비물', ['여권']),
    );
