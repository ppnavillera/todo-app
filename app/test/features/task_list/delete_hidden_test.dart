import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';
import 'package:todo_app/features/menu/menu_data.dart';
import 'package:todo_app/features/task_list/inbox_screen.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/menu_steps.dart';
import '../../support/swipe_steps.dart';
import '../../support/sync_harness.dart';

/// 삭제 대기 중인 할 일을 메뉴·목록·개수에서 뺀다 (00 §8.5, 6A D1, §5.11.7).

/// 참이면 트랜잭션이 모두 실패한다 (확정 실패).
class _FailingStore extends DriftLocalStore {
  _FailingStore() : super(AppDatabase(NativeDatabase.memory()));

  bool dead = false;

  @override
  Future<T> transaction<T>(Future<T> Function() action) =>
      dead ? Future<T>.error(StateError('disk')) : super.transaction(action);
}

/// 기본함: `t1` 「장보기」(태그 「집」, 하위 `k1` 「자식」·`k2` 「끝낸 자식」(완료), 손자 `g1` 「손자」), `t2` 「책 반납」, `t3` 「메모」(노트).
Future<AppTestBed> _open(
  WidgetTester tester, {
  Size size = const Size(500, 900),
  SyncHarness? harness,
}) => openDetailApp(
  tester,
  size: size,
  harness: harness,
  seed: (bed) {
    final remote = bed.harness.remote;
    remote.installSetTaskStatus();
    remote.serverTaskById('t1')!['tags'] = ['집'];
    remote
      ..addTask(taskIn('k1', SyncHarness.inboxId, title: '자식', parentId: 't1'))
      ..addTask({
        ...taskIn(
          'k2',
          SyncHarness.inboxId,
          title: '끝낸 자식',
          parentId: 't1',
          status: 'completed',
        ),
        'completed_at': '2026-11-10T08:30:00.000000+00:00',
      })
      ..addTask(taskIn('g1', SyncHarness.inboxId, title: '손자', parentId: 'k1'));
  },
);

Future<void> _press(WidgetTester tester, String label) async {
  await tester.tap(semantics(label));
  await settle(tester, rounds: 10);
}

MenuModel _model(WidgetTester tester) =>
    tester.widget<InboxScreen>(find.byType(InboxScreen)).model;

int _count(WidgetTester tester, MenuTarget target) =>
    tasksOfTarget(target, _model(tester).inputs).length;

int _menuInboxCount(WidgetTester tester) {
  final model = _model(tester);
  return model.tree(model.inputs).inbox!.count;
}

List<String> _completed(WidgetTester tester) => [
  for (final t in completedTasksOf(MenuTarget.inbox, _model(tester).inputs))
    t.id,
];

/// 다른 기기가 더한 하위를 당겨온다.
Future<void> _pullNewChild(WidgetTester tester, AppTestBed bed) async {
  await tester.runAsync(() async {
    bed.harness.remote.addTask(
      taskIn('new', SyncHarness.inboxId, title: '남이 만든 하위', parentId: 'k1'),
    );
    bed.harness.remote.serverTaskById('new')!['changed_at'] =
        '2026-11-10T09:30:00.000000+00:00';
    await bed.harness.engine.pull();
    await bed.harness.engine.idle();
  });
  await settle(tester, rounds: 10);
}

void _expectShown(WidgetTester tester, {bool newChild = false}) {
  expect(semantics('장보기 열기'), findsOneWidget);
  expect(semantics('자식 열기'), findsOneWidget);
  expect(semantics('손자 열기'), findsOneWidget);
  expect(_menuInboxCount(tester), newChild ? 6 : 5);
  expect(_completed(tester), ['k2']);
}

void _expectHidden(WidgetTester tester) {
  expect(semantics('장보기 열기'), findsNothing);
  expect(semantics('자식 열기'), findsNothing);
  expect(semantics('손자 열기'), findsNothing);
  expect(semantics('책 반납 열기'), findsOneWidget);
  expect(_menuInboxCount(tester), 2);
  expect(_completed(tester), isEmpty);
}

void main() {
  testWidgets('§5.11.7 대기 중에는 자손까지 목록·개수·완료 칸·태그에서 빠지고, ↶ 면 바로 돌아온다', (
    tester,
  ) async {
    final bed = await _open(tester);
    _expectShown(tester);
    expect(_count(tester, MenuTarget.tag('집')), 1);

    await swipeDelete(tester, '장보기');
    _expectHidden(tester);
    expect(_count(tester, MenuTarget.tag('집')), 0);
    expect(_count(tester, MenuTarget.smart(SpecialList.all)), 2);

    await _press(tester, '되돌리기');
    _expectShown(tester);
    expect(_count(tester, MenuTarget.tag('집')), 1);
    await advanceApp(tester, bed, undoNoticeDuration * 2);
    _expectShown(tester);
    await closeApp(tester, bed);
  });

  testWidgets('00 §8.5 확정하는 동안 한 번도 다시 보이지 않는다', (tester) async {
    final bed = await _open(tester);
    final model = _model(tester);
    await swipeDelete(tester, '장보기');
    var leaked = false;
    void watch() => leaked =
        leaked ||
        model.inputs.tasks.any((t) => t.id == 't1' && t.deletedAt == null);
    model.addListener(watch);
    await advanceApp(tester, bed, undoNoticeDuration);
    model.removeListener(watch);
    expect(leaked, isFalse);
    _expectHidden(tester);
    expect(bed.harness.remote.serverTaskById('t1')!['deleted_at'], isNotNull);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 확정하지 못하면 다시 보이고 개수가 돌아온다', (tester) async {
    final store = _FailingStore();
    final bed = await _open(tester, harness: SyncHarness.create(store: store));
    await swipeDelete(tester, '장보기');
    _expectHidden(tester);
    store.dead = true;
    await advanceApp(tester, bed, undoNoticeDuration);
    store.dead = false;
    _expectShown(tester);
    await closeApp(tester, bed);
  });

  testWidgets(
    '00 §8.3 대기 중에 당겨온 남의 하위도 함께 숨기고, 확정이 취소되면 모두 다시 보인다. 그 하위는 지우지 않는다',
    (tester) async {
      final bed = await _open(tester);
      await swipeDelete(tester, '장보기');
      await _pullNewChild(tester, bed);
      expect(semantics('남이 만든 하위 열기'), findsNothing);
      _expectHidden(tester);

      await advanceApp(tester, bed, undoNoticeDuration);
      _expectShown(tester, newChild: true);
      expect(semantics('남이 만든 하위 열기'), findsOneWidget);
      expect(bed.harness.remote.serverTaskById('new')!['deleted_at'], isNull);
      expect(bed.harness.remote.serverTaskById('t1')!['deleted_at'], isNull);
      await closeApp(tester, bed);
    },
  );

  testWidgets('00 §8.3 당겨온 남의 하위가 있어도 ↶ 면 함께 돌아온다', (tester) async {
    final bed = await _open(tester);
    await swipeDelete(tester, '장보기');
    await _pullNewChild(tester, bed);
    await _press(tester, '되돌리기');
    _expectShown(tester, newChild: true);
    expect(semantics('남이 만든 하위 열기'), findsOneWidget);
    await closeApp(tester, bed);
  });

  testWidgets('00 §8.3 확정한 뒤 서버 충돌로 삭제가 취소되면 다시 보인다', (tester) async {
    final bed = await _open(tester);
    await swipeDelete(tester, '장보기');
    await tester.runAsync(() async {
      // 당겨오지 않은 남의 수정: R4 가 충돌한다.
      bed.harness.remote.serverTaskById('t1')!
        ..['title'] = '남의 제목'
        ..['version'] = 9
        ..['changed_at'] = '2026-11-10T09:30:00.000000+00:00';
    });
    await advanceApp(tester, bed, undoNoticeDuration);
    await settle(tester, rounds: 10);
    expect(semantics('남의 제목 열기'), findsOneWidget);
    expect(semantics('자식 열기'), findsOneWidget);
    expect(_menuInboxCount(tester), 5);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 하위만 지우면 그 아래까지 빠지고 상세의 하위 칸에서도 빠진다', (tester) async {
    final bed = await _open(tester, size: const Size(1400, 900));
    await openRow(tester, '장보기');
    expect(semantics('하위 자식 열기'), findsOneWidget);

    await swipeDelete(tester, '자식');
    expect(semantics('하위 자식 열기'), findsNothing);
    expect(semantics('손자 열기'), findsNothing);
    expect(semantics('장보기 열기'), findsOneWidget);
    expect(_menuInboxCount(tester), 3);

    await _press(tester, '되돌리기');
    expect(semantics('하위 자식 열기'), findsOneWidget);
    expect(_menuInboxCount(tester), 5);
    await closeApp(tester, bed);
  });

  testWidgets('§5.5 대기 중인 할 일은 부모 연결 후보에 없다', (tester) async {
    final bed = await _open(tester, size: const Size(1400, 900));
    await swipeDelete(tester, '장보기');
    await openRow(tester, '책 반납');
    await _press(tester, '상세 더보기');
    await tester.pump(const Duration(milliseconds: 500));
    await _press(tester, '부모 작업 연결');
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester, rounds: 10);
    expect(semantics('부모 연결 화면'), findsOneWidget);
    expect(find.text('장보기'), findsNothing);
    expect(find.text('자식'), findsNothing);
    expect(find.text('손자'), findsNothing);
    await closeApp(tester, bed);
  });
}
