import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app.dart';
import 'package:todo_app/app/app_services.dart';
import 'package:todo_app/app/sync_session.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/features/task_list/inbox_screen.dart';
import 'package:todo_app/features/task_list/task_row.dart';

import '../../support/app_harness.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 엔진 `updateTask` 호출을 세고, [failNext] 면 한 번 던진다 (계약 B10). 나머지는 실제 엔진 그대로다.
class _SpyEngine extends SyncEngine {
  _SpyEngine(SyncHarness h)
    : super(
        userId: 'user-a',
        remote: h.remote,
        store: h.store,
        clock: h.clock,
        scheduler: h.scheduler,
        sessions: h.refresher,
        newId: () => 'new-id',
      );

  final calls = <(String, Map<String, Object?>)>[];
  bool failNext = false;

  @override
  Future<void> updateTask(String id, Map<String, Object?> changes, {bool autosave = false, Map<String, Object?>? seen}) {
    calls.add((id, changes));
    if (failNext) {
      failNext = false;
      throw StateError('저장소 오류');
    }
    return super.updateTask(id, changes, autosave: autosave, seen: seen);
  }
}

/// 받은편지함 임시 수정 대화상자 (3B 계약 B10, 00 §8.1 쓰기, Q61·Q73 임시). 가짜 원격·메모리 DB.
/// 행의 단추를 거치지 않고 [showTitleEditDialog] 로 연다 (4B-1 단계 8, Q101).
void main() {
  Future<(AppTestBed, _SpyEngine)> open(WidgetTester tester) async {
    final bed = AppTestBed(signedInUserId: 'user-a');
    final spy = _SpyEngine(bed.harness);
    final services = AppServices(
      auth: bed.auth,
      openSession: (userId) => SyncSession(userId: userId, store: bed.harness.store, engine: spy),
    );
    await tester.runAsync(() async {
      bed.harness.remote.addList(serverList(id: SyncHarness.inboxId, changedAt: '2026-11-10T08:00:00.000000+00:00'));
      bed.harness.remote.addTask(serverTask(id: 't1', changedAt: '2026-11-10T09:00:01.000000+00:00', title: '장보기'));
    });
    await tester.pumpWidget(TodoApp(services: services));
    await settle(tester);
    return (bed, spy);
  }

  /// 목록의 「장보기」 행 자리에서 수정 대화상자를 연다.
  Future<void> openDialog(WidgetTester tester) async {
    final row = find.widgetWithText(TaskRowTile, '장보기');
    unawaited(showTitleEditDialog(tester.element(row), tester.widget<TaskRowTile>(row).row.task!));
    await settle(tester);
  }

  Future<void> editTo(WidgetTester tester, String text) async {
    await openDialog(tester);
    expect(semantics('제목 수정'), findsOneWidget);
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      text,
    );
    await tester.tap(semantics('저장'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400)); // 대화상자 닫힘 전환이 끝나게
    await settle(tester);
  }

  testWidgets(
    '00 §8.1 쓰기 Q61: 수정 대화상자에서 새 제목을 저장하면 updateTask 가 {title: 새 제목} 으로 정확히 1번 불리고 화면·로컬 DB 에 바로 보인다',
    (tester) async {
      final (bed, spy) = await open(tester);
      expect(semantics('장보기 열기'), findsOneWidget);
      expect(semantics('장보기 삭제'), findsOneWidget);
      bed.harness.remote.updateErrors.add(
        const RemoteException.network(),
      ); // 오프라인: 서버는 받지 못해도 로컬에 먼저

      await editTo(tester, '우유 사기');

      expect(spy.calls, hasLength(1));
    expect(spy.calls.single.$1, 't1');
    expect(spy.calls.single.$2, {'title': '우유 사기'});
      expect(find.byType(AlertDialog), findsNothing);
      expect(semantics('우유 사기'), findsOneWidget);
      final local = await tester.runAsync(() => bed.harness.localTask('t1'));
      expect(local!['title'], '우유 사기');
      final queue = (await tester.runAsync(
        () => bed.harness.store.queueEntries(),
      ))!;
      expect([for (final e in queue) e.kind], [queueUpdateRow]);
      expect(tester.takeException(), isNull);
      await closeApp(tester, bed);
    },
  );

  testWidgets('00 §8.1 쓰기 Q73: 같은 제목으로 저장하면 updateTask 를 부르지 않고 대화상자만 닫힌다', (
    tester,
  ) async {
    final (bed, spy) = await open(tester);
    await editTo(tester, '장보기');
    expect(spy.calls, isEmpty);
    expect(find.byType(AlertDialog), findsNothing);
    expect(
      await tester.runAsync(() => bed.harness.store.queueEntries()),
      isEmpty,
    );
    await closeApp(tester, bed);
  });

  testWidgets('00 §8.1 쓰기 Q73: 공백뿐이거나 빈 제목으로 저장하면 updateTask 를 부르지 않는다', (
    tester,
  ) async {
    final (bed, spy) = await open(tester);
    await editTo(tester, '   ');
    await editTo(tester, '');
    expect(spy.calls, isEmpty);
    expect(semantics('장보기'), findsOneWidget);
    await closeApp(tester, bed);
  });

  testWidgets('00 §8.1 쓰기 Q30·Q73: 앞뒤 공백은 자르지 않고 그대로 저장한다', (tester) async {
    final (bed, spy) = await open(tester);
    await editTo(tester, ' 우유 ');
    expect(spy.calls, hasLength(1));
    expect(spy.calls.single.$1, 't1');
    expect(spy.calls.single.$2, {'title': ' 우유 '});
    await closeApp(tester, bed);
  });

  testWidgets(
    '00 §8.1 쓰기 Q61: updateTask 가 던져도 잡히지 않는 예외로 번지지 않고 저장 오류 줄이 보인다',
    (tester) async {
      final (bed, spy) = await open(tester);
      spy.failNext = true;
      await editTo(tester, '우유 사기');
      expect(spy.calls, hasLength(1));
      expect(tester.takeException(), isNull);
      expect(semanticsStarting('저장 오류'), findsOneWidget);
      expect(semantics('장보기'), findsOneWidget, reason: '던진 호출은 로컬을 바꾸지 않았다');
      await closeApp(tester, bed);
    },
  );

  /// 의미 트리 전체에서 이름이 정확히 [label] 인 노드 (합쳐진 노드의 이름은 다른 이름과 이어지므로 걸리지 않는다).
  List<SemanticsNode> nodesLabelled(WidgetTester tester, String label) {
    final found = <SemanticsNode>[];
    bool visit(SemanticsNode node) {
      if (node.label == label) {
        found.add(node);
      }
      node.visitChildren(visit);
      return true;
    }

    visit(tester.binding.renderViews.single.owner!.semanticsOwner!.rootSemanticsNode!);
    return found;
  }

  testWidgets(
    '00 §8.1 쓰기 Q61 (검수 1회차 SAVE-A11Y): 대화상자의 저장 버튼은 플랫폼과 무관하게 이름이 정확히 「저장」 인 따로 선 버튼 노드다 — '
    'macOS·iOS 에서는 AlertDialog 가 이름 붙은 explicitChildNodes 래퍼를 두지 않아 저장 노드가 대화상자 노드에 합쳐질 수 있다 (웹 Chrome on Mac 이 macOS)',
    (tester) async {
      final (bed, _) = await open(tester);
      await openDialog(tester);
      expect(find.byType(AlertDialog), findsOneWidget);

      final nodes = nodesLabelled(tester, '저장');
      expect(nodes, hasLength(1), reason: '이름이 정확히 「저장」 인 노드가 하나 ($defaultTargetPlatform)');
      final data = nodes.single.getSemanticsData();
      expect(data.flagsCollection.isButton, isTrue, reason: '버튼');
      expect(data.hasAction(SemanticsAction.tap), isTrue, reason: '누를 수 있음');
      expect(data.role, isNot(SemanticsRole.alertDialog), reason: '대화상자 노드에 합쳐지지 않음');
      expect(data.flagsCollection.scopesRoute, isFalse, reason: '경로 노드가 아님');
      expect(nodes.single.childrenCount, 0, reason: '다른 노드를 품지 않은 잎 노드');

      await tester.tap(semantics('저장'));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 400));
      await settle(tester);
      expect(find.byType(AlertDialog), findsNothing);
      await closeApp(tester, bed);
    },
    variant: TargetPlatformVariant(const {TargetPlatform.android, TargetPlatform.iOS, TargetPlatform.macOS}),
  );
}
