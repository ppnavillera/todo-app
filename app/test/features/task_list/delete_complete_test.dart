import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/screen_strings.dart' as str;
import 'package:todo_app/app/task_actions.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/features/task_list/inbox_screen.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/menu_steps.dart';
import '../../support/swipe_steps.dart';
import '../../support/sync_harness.dart';

/// 삭제 대기 중인 하위의 부모를 완료해도 그 하위(와 그 아래)는 닫지 않는다. §5.11.7 「되돌리면 저장소에 남는 흔적이 없다」,
/// 확정 때 「완료 상태는 바꾸지 않는다」. §5.5·Q85 「미완료 자손 전부 완료」의 예외다.

/// `t1` 「장보기」 → `k1` 「자식」 → `g1` 「손자」, `t1` → `k3` 「둘째」. `t2` 「책 반납」.
Future<AppTestBed> _open(WidgetTester tester) => openDetailApp(
  tester,
  size: const Size(1400, 900),
  seed: (bed) => bed.harness.remote
    ..installSetTaskStatus()
    ..addTask(taskIn('k1', SyncHarness.inboxId, title: '자식', parentId: 't1'))
    ..addTask(taskIn('g1', SyncHarness.inboxId, title: '손자', parentId: 'k1'))
    ..addTask(taskIn('k3', SyncHarness.inboxId, title: '둘째', parentId: 't1')),
);

Future<void> _press(WidgetTester tester, String label) async {
  await tester.tap(semantics(label));
  await settle(tester, rounds: 10);
}

TaskActions _actions(WidgetTester tester) =>
    tester.widget<InboxScreen>(find.byType(InboxScreen)).model.deletes!;

Map<String, Object?> _server(AppTestBed bed, String id) =>
    bed.harness.remote.serverTaskById(id)!;

/// 서버와 로컬이 모두 [status] 다.
Future<void> _expectStatus(
  WidgetTester tester,
  AppTestBed bed,
  List<String> ids,
  String status,
) async {
  for (final id in ids) {
    expect(_server(bed, id)['status'], status, reason: 'server $id');
    final local = await tester.runAsync(() => bed.harness.localTask(id));
    expect(local!['status'], status, reason: 'local $id');
  }
}

/// 다른 기기의 변경을 당겨온다.
Future<void> _pull(
  WidgetTester tester,
  AppTestBed bed,
  void Function() change,
) async {
  await tester.runAsync(() async {
    change();
    await bed.harness.engine.pull();
    await bed.harness.engine.idle();
  });
  await settle(tester, rounds: 10);
}

void main() {
  testWidgets('§5.11.7 상세에서 부모를 완료하고 ↶ 해도 대기하던 하위와 손자는 미완료다', (tester) async {
    final bed = await _open(tester);
    await openRow(tester, '장보기');
    await swipeDelete(tester, '자식');
    await _press(tester, str.a11yDetailComplete);
    await _expectStatus(tester, bed, ['t1', 'k3'], 'completed');
    await _expectStatus(tester, bed, ['k1', 'g1'], 'open');
    await _press(tester, '되돌리기'); // 상세 완료는 ↶ 대상이 아니다: 삭제를 되돌린다
    await advanceApp(tester, bed, undoNoticeDuration * 2);
    await _expectStatus(tester, bed, ['k1', 'g1'], 'open');
    expect(_server(bed, 'k1')['deleted_at'], isNull);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 목록에서 부모를 완료해도 대기하던 하위는 미완료인 채 휴지통에 간다', (tester) async {
    final bed = await _open(tester);
    await swipeDelete(tester, '자식');
    await _press(tester, '장보기 완료');
    await advanceApp(tester, bed, undoNoticeDuration);
    await _expectStatus(tester, bed, ['t1', 'k3'], 'completed');
    await _expectStatus(tester, bed, ['k1', 'g1'], 'open');
    expect(_server(bed, 'k1')['deleted_at'], isNotNull);
    expect(_server(bed, 'g1')['deleted_at'], isNotNull);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 목록 완료를 ↶ 해도 대기하던 하위는 미완료인 채 휴지통에 간다', (tester) async {
    final bed = await _open(tester);
    await swipeDelete(tester, '자식');
    await _press(tester, '장보기 완료');
    await _press(tester, '되돌리기');
    await advanceApp(tester, bed, undoNoticeDuration);
    await _expectStatus(tester, bed, ['t1', 'k1', 'g1'], 'open');
    expect(_server(bed, 'k1')['deleted_at'], isNotNull);
    await closeApp(tester, bed);
  });

  testWidgets('00 §8.3 부모 완료 뒤 삭제가 충돌로 취소되면 하위는 미완료로 다시 보인다', (tester) async {
    final bed = await _open(tester);
    await swipeDelete(tester, '자식');
    await _press(tester, '장보기 완료');
    await tester.runAsync(() async {
      _server(bed, 'k1')
        ..['title'] = '남의 제목'
        ..['version'] = 9
        ..['changed_at'] = '2026-11-10T09:30:00.000000+00:00';
    });
    await advanceApp(tester, bed, undoNoticeDuration);
    await settle(tester, rounds: 10);
    expect(_server(bed, 'k1')['deleted_at'], isNull);
    await _expectStatus(tester, bed, ['k1', 'g1'], 'open');
    expect(semantics('남의 제목 열기'), findsOneWidget);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 두 대기가 겹쳐 있어도 둘 다 닫지 않고 나머지는 닫는다', (tester) async {
    final bed = await _open(tester);
    await swipeDelete(tester, '손자');
    await swipeDelete(tester, '둘째');
    await _press(tester, '장보기 완료');
    await advanceApp(tester, bed, undoNoticeDuration);
    await _expectStatus(tester, bed, ['t1', 'k1'], 'completed');
    await _expectStatus(tester, bed, ['g1', 'k3'], 'open');
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 대기 중에 다른 트리로 옮겨진 것도 그 새 부모의 완료가 닫지 않는다', (tester) async {
    final bed = await _open(tester);
    await swipeDelete(tester, '자식');
    await _pull(tester, bed, () {
      _server(bed, 'k1')
        ..['parent_id'] = 't2'
        ..['version'] = 5
        ..['changed_at'] = '2026-11-10T09:30:00.000000+00:00';
    });
    await _press(tester, '책 반납 완료');
    await _expectStatus(tester, bed, ['t2'], 'completed');
    await _expectStatus(tester, bed, ['k1', 'g1'], 'open');
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 휴지통에 간 부모 밑에 새로 온 하위는 위 부모의 완료가 닫지 않는다', (tester) async {
    final bed = await _open(tester);
    await swipeDelete(tester, '자식');
    await advanceApp(tester, bed, undoNoticeDuration);
    await _pull(tester, bed, () {
      bed.harness.remote.addTask(
        taskIn('new', SyncHarness.inboxId, title: '늦은 하위', parentId: 'k1'),
      );
      _server(bed, 'new')['changed_at'] = '2026-11-10T09:30:00.000000+00:00';
    });
    await _press(tester, '장보기 완료');
    await _expectStatus(tester, bed, ['t1'], 'completed');
    await _expectStatus(tester, bed, ['new'], 'open');
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 삭제를 준비하는 중인 하위도 부모 완료가 닫지 않는다 (목록·상세)', (tester) async {
    for (final label in ['장보기 완료', str.a11yDetailComplete]) {
      final bed = await _open(tester);
      if (label == str.a11yDetailComplete) {
        await openRow(tester, '장보기');
      }
      final gate = Completer<bool>();
      Future<bool> closer(Set<String> ids) => gate.future;
      _actions(tester).addDeleteCloser(closer);
      await swipeDelete(tester, '자식');
      await _press(tester, label);
      await _expectStatus(tester, bed, ['t1', 'k3'], 'completed');
      await _expectStatus(tester, bed, ['k1', 'g1'], 'open');
      gate.complete(false);
      await settle(tester, rounds: 10);
      _actions(tester).removeDeleteCloser(closer);
      await closeApp(tester, bed);
    }
  });
}
