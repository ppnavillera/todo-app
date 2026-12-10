import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';
import 'package:todo_app/features/task_list/list_body.dart';
import 'package:todo_app/features/task_list/task_row.dart';

import '../../support/app_harness.dart';
import '../../support/menu_steps.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 길게 눌러 끌어 순서 바꾸기 (spec §4.10·§7.6·00 §8.4, 4A-2 계약 ITEM-137·K4·A41·Q97).
/// 이 파일은 생성자 자체 점검용이다 — 평가자 판정은 브라우저 조작(계약 4장 「평가 판정 조건」)이다. 위젯 테스트 시계는 2026-11-10.
void main() {
  Finder body() => find.byType(TaskListBody);

  /// 화면 본문 안의 줄 제목들을 위에서 아래로.
  List<String> titles(WidgetTester tester) {
    final found = <(double, String)>[
      for (final t in tester.widgetList<TaskRowTile>(find.descendant(of: body(), matching: find.byType(TaskRowTile))))
        (tester.getTopLeft(find.byWidget(t)).dy, t.row.task?.title ?? ''),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    return [for (final e in found) e.$2];
  }

  void seed(AppTestBed bed) {
    bed.harness.remote
      ..addTask(taskIn('t-a', SyncHarness.inboxId, title: 'A', sortOrder: 1))
      ..addTask(taskIn('t-a1', SyncHarness.inboxId, title: 'A1', sortOrder: 1, parentId: 't-a'))
      ..addTask(taskIn('t-a2', SyncHarness.inboxId, title: 'A2', sortOrder: 2, parentId: 't-a'))
      ..addTask(taskIn('t-b', SyncHarness.inboxId, title: 'B', sortOrder: 2))
      ..addTask(taskIn('t-c', SyncHarness.inboxId, title: 'C', sortOrder: 3));
  }

  Future<AppTestBed> openApp(WidgetTester tester, {void Function(AppTestBed)? extra}) =>
      openMenuApp(tester, size: const Size(411, 900), seed: (bed) {
        seed(bed);
        extra?.call(bed);
      });

  /// [title] 줄을 길게 누른 채 [to] 줄의 위(위쪽 절반)로 끌었다 놓는다. 마우스·손가락 모두 같은 조작이다.
  Future<void> dragTo(WidgetTester tester, String title, String to, {PointerDeviceKind kind = PointerDeviceKind.touch, bool below = false}) async {
    final from = tester.getCenter(find.text(title));
    final target = tester.getCenter(find.text(to)) + Offset(0, below ? 30 : -22);
    final gesture = await tester.startGesture(from, kind: kind);
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
    final steps = 8;
    for (var i = 1; i <= steps; i++) {
      await gesture.moveTo(Offset.lerp(from, target, i / steps)!);
      await tester.pump(const Duration(milliseconds: 30));
    }
    await gesture.up();
    await settle(tester, rounds: 10);
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<List<Map<String, Object?>>> savedOrders(WidgetTester tester, AppTestBed bed) async =>
      (await tester.runAsync(() => bed.harness.store.allRows('sort_orders')))!;

  group('§4.10 A41 K4 사용자 설정 정렬·그룹 없음인 일반 목록에서 길게 눌러 끌기', () {
    for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
      testWidgets('§4.10 A41 ${kind.name}: 세 번째 줄을 길게 눌러 맨 위로 끌면 순서가 바뀌고 sort_orders(list:{id}) 에 저장돼 서버로 간다', (tester) async {
        final bed = await openApp(tester);
        expect(titles(tester), ['A', 'A1', 'A2', 'B', 'C']);

        await dragTo(tester, 'C', 'A', kind: kind);

        expect(titles(tester), ['C', 'A', 'A1', 'A2', 'B'], reason: '끌린 줄이 맨 위, 하위 할 일은 부모를 따라간다');
        final rows = await savedOrders(tester, bed);
        expect({for (final r in rows) r['view_key']}, {'list:${SyncHarness.inboxId}'});
        expect({for (final r in rows) r['task_id']}, {'t-a', 't-a1', 't-a2', 't-b', 't-c'}, reason: '보이는 줄 전부의 값이 한 번에 저장된다');
        await settle(tester, rounds: 12);
        expect(bed.harness.remote.upsertCallsLog.where((c) => c.table == 'sort_orders'), hasLength(1), reason: '요청 한 번');
        final server = bed.harness.remote.tables['sort_orders']!;
        expect({for (final r in server) r['view_key']}, {'list:${SyncHarness.inboxId}'}, reason: '서버에도 같은 보기 키');
        await closeApp(tester, bed);
      });
    }

    testWidgets('§4.10 A41 접근성을 켠 상태에서도 같은 조작으로 끌린다 (의미 트리가 포인터를 막지 않는다)', (tester) async {
      final handle = tester.ensureSemantics();
      final bed = await openApp(tester);

      await dragTo(tester, 'C', 'A', kind: PointerDeviceKind.mouse);

      expect(titles(tester), ['C', 'A', 'A1', 'A2', 'B']);
      handle.dispose();
      await closeApp(tester, bed);
    });

    testWidgets('§4.10 A41 짧게 누르거나 바로 끌면(길게 누르지 않으면) 순서가 안 바뀐다 (화면 스크롤과 구별)', (tester) async {
      final bed = await openApp(tester);
      final from = tester.getCenter(find.text('C'));
      final gesture = await tester.startGesture(from);
      await gesture.moveBy(const Offset(0, -150));
      await tester.pump(const Duration(milliseconds: 50));
      await gesture.up();
      await settle(tester);

      expect(titles(tester), ['A', 'A1', 'A2', 'B', 'C']);
      expect(await savedOrders(tester, bed), isEmpty);
      await closeApp(tester, bed);
    });

    testWidgets('§4.10 A41 하위 할 일은 같은 부모의 하위끼리만 순서가 바뀌고 맨 위 줄과 섞이지 않는다', (tester) async {
      final bed = await openApp(tester);

      // A2 를 A1 위로.
      await dragTo(tester, 'A2', 'A1');
      expect(titles(tester), ['A', 'A2', 'A1', 'B', 'C']);

      // A2 를 B 위로 끌어도 맨 위 단계로 나가지 않는다.
      await dragTo(tester, 'A2', 'C');
      expect(titles(tester).first, 'A');
      expect(titles(tester).indexOf('A2'), lessThan(titles(tester).indexOf('B')));
      await closeApp(tester, bed);
    });

    testWidgets('§4.10 Q97 끌어 순서를 바꾼 뒤 새 할 일은 맨 위다 (sort_orders 가 있어도)', (tester) async {
      final bed = await openApp(tester);
      await dragTo(tester, 'C', 'A');
      expect(titles(tester).first, 'C');

      await tester.runAsync(() => bed.harness.engine.createTask('새 일', listId: null, atTop: true));
      await settle(tester);

      expect(titles(tester).first, '새 일');
      await closeApp(tester, bed);
    });
  });

  group('§4.10 A41 끌 수 없는 보기', () {
    testWidgets('§4.10 A41 정렬이 사용자 설정이 아니면(우선 순위) 끌려도 순서가 안 바뀐다', (tester) async {
      final bed = await openApp(tester, extra: (bed) {
        bed.harness.remote.tables['lists']!.removeWhere((r) => r['id'] == SyncHarness.inboxId);
        bed.harness.remote.addList({...serverList(id: SyncHarness.inboxId, changedAt: '2026-11-10T08:00:00.000000+00:00'), 'sort_by': 'priority', 'sort_dir': 'desc'});
      });
      final before = titles(tester);

      await dragTo(tester, 'C', 'A');

      expect(titles(tester), before);
      expect(await savedOrders(tester, bed), isEmpty);
      await closeApp(tester, bed);
    });

    testWidgets('§4.10 A41 그룹이 있으면(우선 순위) 끌려도 순서가 안 바뀐다', (tester) async {
      final bed = await openApp(tester, extra: (bed) {
        bed.harness.remote.tables['lists']!.removeWhere((r) => r['id'] == SyncHarness.inboxId);
        bed.harness.remote.addList({...serverList(id: SyncHarness.inboxId, changedAt: '2026-11-10T08:00:00.000000+00:00'), 'group_by': 'priority'});
      });
      expect(find.byType(SectionHeaderTile), findsWidgets);
      final before = titles(tester);

      await dragTo(tester, 'C', 'A');

      expect(titles(tester), before);
      expect(await savedOrders(tester, bed), isEmpty);
      await closeApp(tester, bed);
    });

    testWidgets('§4.10 A41 특수 목록(오늘)에서는 끌려도 순서가 안 바뀐다', (tester) async {
      final bed = await openMenuApp(tester, size: const Size(900, 1200), seed: (bed) {
        bed.harness.remote
          ..addTask(taskIn('t-a', SyncHarness.inboxId, title: 'A', start: '2026-11-10T00:00:00', sortOrder: 1))
          ..addTask(taskIn('t-b', SyncHarness.inboxId, title: 'B', start: '2026-11-10T00:00:00', sortOrder: 2))
          ..addTask(taskIn('t-c', SyncHarness.inboxId, title: 'C', start: '2026-11-10T00:00:00', sortOrder: 3));
      });
      await tester.tap(menuLine('오늘'));
      await settle(tester);
      final before = titles(tester);

      await dragTo(tester, 'C', 'A');

      expect(titles(tester), before);
      expect(await savedOrders(tester, bed), isEmpty);
      await closeApp(tester, bed);
    });
  });

  group('§4.10 K4 끌 수 있는 보기에서도 기존 줄 조작은 그대로다', () {
    testWidgets('§4.10 접기 표시와 수정·삭제 단추가 끌기 목록 안에서도 눌린다', (tester) async {
      final bed = await openApp(tester);

      await tester.tap(find.bySemanticsLabel('A 접기'));
      await settle(tester);

      expect(titles(tester), ['A', 'B', 'C']);
      expect(find.bySemanticsLabel('B 수정'), findsOneWidget);
      expect(find.bySemanticsLabel('B 삭제'), findsOneWidget);
      await closeApp(tester, bed);
    });

    testWidgets('§4.10 끌기 목록에서도 순서 값이 사용자 설정 정렬의 순서와 같다 (sort_orders 값이 tasks.sort_order 를 이긴다)', (tester) async {
      final bed = await openApp(tester, extra: (bed) {
        bed.harness.remote.tables['sort_orders']!.add(
          tableRow('sort_orders', 'so1', changedAt: '2026-11-10T09:30:00.000000+00:00', extra: {'view_key': listViewKey(SyncHarness.inboxId), 'task_id': 't-c', 'sort_order': -5.0}),
        );
      });
      expect(titles(tester).first, 'C');
      await closeApp(tester, bed);
    });
  });
}
