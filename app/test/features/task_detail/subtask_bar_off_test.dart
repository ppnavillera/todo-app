import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/sync_session.dart';
import 'package:todo_app/features/task_detail/detail_frame.dart';
import 'package:todo_app/features/task_detail/task_detail_view.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/menu_steps.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 「빠른 추가 바」 설정이 꺼진 갈래 (spec §5.5 F5 5, ITEM-157 step 3, 4B-2 A28). 설정 화면이 아직 없어서 앱 전체로는 켤 수 없으므로
/// 상세 위젯을 직접 띄워 `quickAddBarEnabled: false` 로 확인한다 (위젯 테스트로만 판정).
void main() {
  Future<(AppTestBed, SyncSession)> mount(
    WidgetTester tester, {
    String taskId = 't1',
  }) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bed = AppTestBed(signedInUserId: 'user-a');
    await tester.runAsync(() async {
      bed.harness.remote
        ..addList(
          serverList(
            id: SyncHarness.inboxId,
            changedAt: '2026-11-10T08:00:00.000000+00:00',
          ),
        )
        ..installPurgeTasks()
        ..addTask(
          taskIn('t1', SyncHarness.inboxId, title: '장보기', sortOrder: 1),
        );
      await bed.harness.engine.pull();
    });
    final session = SyncSession(
      userId: 'user-a',
      store: bed.harness.store,
      engine: bed.harness.engine,
      clock: bed.harness.clock,
      scheduler: bed.harness.scheduler,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TaskDetailView(
            session: session,
            taskId: taskId,
            frame: DetailFrame.panel,
            onClose: () {},
            quickAddBarEnabled: false,
          ),
        ),
      ),
    );
    await settle(tester);
    return (bed, session);
  }

  Future<void> tapAt(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
  }

  Future<List<Map<String, Object?>>> rowsOf(
    WidgetTester tester,
    AppTestBed bed,
  ) async => (await tester.runAsync(() => bed.harness.localTasks()))!;

  int purgeCalls(AppTestBed bed) =>
      bed.harness.remote.rpcCalls.where((c) => c.name == 'purge_tasks').length;

  String titleText(WidgetTester tester) =>
      tester.widget<TextField>(detailTitleField).controller!.text;

  testWidgets('§5.5 A28 바 꺼짐: 「하위 할일 추가」는 빠른 추가를 열지 않고 빈 하위 행을 만들어 새 상세로 간다', (
    tester,
  ) async {
    final (bed, _) = await mount(tester);
    await tapAt(tester, semantics('하위 할일 추가'));
    expect(semantics('빠른 추가'), findsNothing);
    expect(titleText(tester), '');
    expect(semantics('상세 뒤로'), findsOneWidget);
    final rows = await rowsOf(tester, bed);
    final child = rows.singleWhere((r) => r['parent_id'] == 't1');
    expect(child['title'], '');
    expect(child['list_id'], SyncHarness.inboxId);
    await closeApp(tester, bed);
  });

  testWidgets(
    '§5.5 A28 H-r 바 꺼짐: 빈 하위로 들어갔다가 아무것도 쓰지 않고 뒤로 가면 그 빈 하위만 정리되고 부모는 남는다',
    (tester) async {
      final (bed, _) = await mount(tester);
      await tapAt(tester, semantics('하위 할일 추가'));
      await tapAt(tester, semantics('상세 뒤로'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await settle(tester);
      final rows = await rowsOf(tester, bed);
      expect(rows.where((r) => r['parent_id'] == 't1'), isEmpty);
      expect(rows.any((r) => r['id'] == 't1'), isTrue);
      expect(purgeCalls(bed), 1);
      expect(titleText(tester), '장보기');
      await closeApp(tester, bed);
    },
  );

  testWidgets('§5.5 A28 바 꺼짐: 하위에 제목을 쓰고 뒤로 가면 정리되지 않고 하위 줄로 보인다', (
    tester,
  ) async {
    final (bed, _) = await mount(tester);
    await tapAt(tester, semantics('하위 할일 추가'));
    await tester.enterText(detailTitleField, '조사');
    await tester.pump();
    await tapAt(tester, semantics('상세 뒤로'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await settle(tester);
    expect(semantics('하위 조사 열기'), findsOneWidget);
    expect(purgeCalls(bed), 0);
    await closeApp(tester, bed);
  });

  testWidgets(
    '§5.5 A28 V15 바 꺼짐: 빈 하위의 빈 하위(깊이 2)에서 상세가 통째로 사라지면 안쪽부터 차례로 정리된다',
    (tester) async {
      final (bed, _) = await mount(tester);
      await tapAt(tester, semantics('하위 할일 추가'));
      await tapAt(tester, semantics('하위 할일 추가'));
      expect(
        (await rowsOf(tester, bed)).where((r) => r['title'] == ''),
        hasLength(2),
      );
      expect(purgeCalls(bed), 0, reason: '들어가는 길에서는 정리 판정이 없다');
      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester, rounds: 10);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await settle(tester);
      final rows = await rowsOf(tester, bed);
      expect(rows.where((r) => r['title'] == ''), isEmpty);
      expect(rows.map((r) => r['id']), contains('t1'));
      expect(purgeCalls(bed), 2);
      await tester.runAsync(bed.harness.dispose);
      await tester.pump(const Duration(milliseconds: 10));
    },
  );

  testWidgets('§5.2 §5.5 화면 기록에 쌓인 새 부모는 날짜가 있으면 빈 하위가 정리된 뒤에도 남는다 [추정]', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final (bed, _) = await mount(tester);
    await tapAt(tester, semantics('상세 더보기'));
    await tapAt(tester, semantics('더 보기'));
    await tapAt(tester, semantics('저장 후 추가'));
    await tapAt(tester, semantics('날짜 및 주의사항'));
    await tapAt(tester, semantics('11월 13일'));
    await tapAt(tester, semantics('저장'));
    final parent = (await rowsOf(
      tester,
      bed,
    )).singleWhere((r) => r['title'] == '')['id'];
    await tapAt(tester, semantics('하위 할일 추가'));
    await tester.pumpWidget(const SizedBox.shrink());
    await settle(tester, rounds: 10);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await settle(tester);

    final blank = (await rowsOf(tester, bed)).where((r) => r['title'] == '');
    expect(blank.map((r) => r['id']), [parent]);
    expect(purgeCalls(bed), 1, reason: '하위만 정리한다');
    await tester.runAsync(bed.harness.dispose);
    await tester.pump(const Duration(milliseconds: 10));
    handle.dispose();
  });
}
