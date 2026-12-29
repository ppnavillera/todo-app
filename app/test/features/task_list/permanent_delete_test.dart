import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart' show advanceApp;
import '../../support/rows.dart';
import '../../support/swipe_steps.dart';
import '../../support/sync_harness.dart';

/// 서버에 저장된 적 없는 할 일을 지울 때의 「영구 삭제」 확인 창 (00 §8.3, spec §5.11.8, 문구 Q7. 3C K16·K17).
const _title = '영구 삭제';
const _taskBody = '이러한 내용을 영구적으로 삭제하시겠습니까?';
const _noteBody = '이 노트는 영구히 지워질 것이다. 삭제하시겠습니까?';
const _old = '2026-11-10T08:00:00.000000+00:00';

Future<AppTestBed> _open(WidgetTester tester) async {
  final bed = AppTestBed(
    signedInUserId: 'user-a',
    harness: SyncHarness.create(),
  );
  await tester.runAsync(() async {
    bed.harness.remote
      ..addList(serverList(id: SyncHarness.inboxId, changedAt: _old))
      ..addTask(
        serverTask(id: 'x', changedAt: _old, title: '서버 글', version: 1),
      );
  });
  await tester.pumpWidget(TodoApp(services: bed.services));
  await settle(tester);
  return bed;
}

/// 서버가 거절해 화면에 남은 새 할 일.
Future<String> _kept(
  WidgetTester tester,
  AppTestBed bed,
  String title, {
  String? parentId,
}) async {
  bed.harness.remote.insertErrors.add(
    const RemoteException(status: 422, message: 'LIMIT_EXCEEDED'),
  );
  late String id;
  await tester.runAsync(() async {
    id = (await bed.harness.engine.createTask(title, parentId: parentId))!;
  });
  await settle(tester, rounds: 12);
  return id;
}

Future<void> _press(WidgetTester tester, String label) async {
  await tester.tap(semantics(label));
  await settle(tester, rounds: 12);
}

Future<Map<String, Object?>?> _row(
  WidgetTester tester,
  AppTestBed bed,
  String id,
) => tester.runAsync<Map<String, Object?>?>(() => bed.harness.localTask(id));

void main() {
  testWidgets(
    '§5.11.8 K16 거절돼 남은 할 일을 지우면 「영구 삭제」를 묻고, 취소하면 그대로, 확인하면 로컬에서만 지운다',
    (tester) async {
      final bed = await _open(tester);
      final id = await _kept(tester, bed, '남은 글');
      expect(semanticsStarting('동기화 오류'), findsOneWidget);

      await swipeDelete(tester, '남은 글');
      expect(find.text(_title), findsOneWidget);
      expect(find.text(_taskBody), findsOneWidget);
      await _press(tester, '취소');
      expect(await _row(tester, bed, id), isNotNull);
      expect(find.text('남은 글'), findsOneWidget);

      await swipeDelete(tester, '남은 글');
      await _press(tester, '확인');
      await advanceApp(tester, bed, undoNoticeDuration);
      expect(await _row(tester, bed, id), isNull);
      expect(find.text('남은 글'), findsNothing);
      expect(semanticsStarting('동기화 오류'), findsNothing);
      expect(bed.harness.remote.trashCalls, 0);
      await closeApp(tester, bed);
    },
  );

  testWidgets('§5.11.8 K16 노트는 노트 문구, 하위가 둘 있으면 「3개의 작업…」을 묻는다', (
    tester,
  ) async {
    final bed = await _open(tester);
    final note = await _kept(tester, bed, '남은 노트');
    unawaited(bed.harness.engine.updateTask(note, {'kind': 'note'}));
    await settle(tester, rounds: 12);
    await swipeDelete(tester, '남은 노트');
    expect(find.text(_noteBody), findsOneWidget);
    await _press(tester, '취소');

    final parent = await _kept(tester, bed, '부모');
    unawaited(bed.harness.engine.createTask('하위1', parentId: parent));
    await settle(tester, rounds: 12);
    unawaited(bed.harness.engine.createTask('하위2', parentId: parent));
    await settle(tester, rounds: 12);
    await swipeDelete(tester, '부모');
    expect(find.text('3개의 작업을 삭제하시겠습니까?'), findsOneWidget);
    await _press(tester, '확인');
    await advanceApp(tester, bed, undoNoticeDuration);
    expect(await _row(tester, bed, parent), isNull);
    expect(find.text('하위1'), findsNothing);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.8 K17 서버에 있는 할 일과 아직 보내지 않은 새 할 일은 묻지 않는다', (
    tester,
  ) async {
    final bed = await _open(tester);
    await swipeDelete(tester, '서버 글');
    expect(find.text(_title), findsNothing);
    await advanceApp(tester, bed, undoNoticeDuration);
    expect(find.text('서버 글'), findsNothing);

    bed.harness.remote.insertErrors.add(const RemoteException.network());
    late String id;
    await tester.runAsync(() async {
      id = (await bed.harness.engine.createTask('보내기 전'))!;
    });
    await settle(tester, rounds: 12);
    await swipeDelete(tester, '보내기 전');
    expect(find.text(_title), findsNothing);
    await advanceApp(tester, bed, undoNoticeDuration);
    expect(find.text('보내기 전'), findsNothing);
    expect(await _row(tester, bed, id), isNotNull, reason: '휴지통으로 간다');
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.8 K17 제목·본문·항목·하위·첨부가 모두 빈 남은 할 일은 묻지 않는다', (
    tester,
  ) async {
    final bed = await _open(tester);
    final id = await _kept(tester, bed, ' ');
    expect(
      await tester.runAsync(() => bed.harness.engine.permanentDeleteOf(id)),
      isNull,
    );
    unawaited(bed.harness.engine.updateTask(id, {'content': '본문'}));
    await settle(tester, rounds: 12);
    expect(
      await tester.runAsync(() => bed.harness.engine.permanentDeleteOf(id)),
      (note: false, count: 1),
    );
    await closeApp(tester, bed);
  });
}
