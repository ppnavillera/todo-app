import 'package:flutter/material.dart' show Icons, TextField;
import 'package:flutter/widgets.dart' show Key, Offset, Size;
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/menu_steps.dart';
import '../../support/sync_harness.dart';

/// 화면 기록 스택 (spec §5.5, H-l, 4B-2 A27): 하위로 들어가면 쌓이고, `상세 뒤로`·Esc·시스템 뒤로가기는 한 단계씩 돌아가며
/// 맨 바닥에서만 상세가 닫힌다. 들어갈 때는 예약된 저장만 실행하고 정리 판정은 하지 않는다 (V15·R2).
void main() {
  Future<void> tapAt(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
  }

  String titleText(WidgetTester tester) =>
      tester.widget<TextField>(detailTitleField).controller!.text;

  Future<List<Map<String, Object?>>> rowsOf(
    WidgetTester tester,
    AppTestBed bed,
  ) async => (await tester.runAsync(() => bed.harness.localTasks()))!;

  Future<AppTestBed> openApp(WidgetTester tester, {required Size size}) =>
      openDetailApp(
        tester,
        size: size,
        seed: (b) {
          b.harness.remote.installPurgeTasks();
          b.harness.remote
            ..addTask(
              taskIn('c1', SyncHarness.inboxId, title: '조사', parentId: 't1'),
            )
            ..addTask(
              taskIn('c2', SyncHarness.inboxId, title: '비교', parentId: 'c1'),
            );
        },
      );

  Future<void> afterClose(WidgetTester tester) async {
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester, rounds: 10);
  }

  for (final (frame, size) in const [
    ('아래 시트(500)', Size(500, 900)),
    ('가운데 팝업(900)', Size(900, 900)),
    ('오른쪽 패널(1400)', Size(1400, 900)),
  ]) {
    group('§5.5 A27 화면 기록 스택 $frame', () {
      testWidgets('§5.5 A27 ← 는 맨 바닥에서는 「상세 닫기」, 하위로 들어가면 「상세 뒤로」다', (
        tester,
      ) async {
        final bed = await openApp(tester, size: size);
        await openRow(tester, '장보기');
        expect(semantics('상세 뒤로'), findsNothing);
        await tapAt(tester, semantics('하위 조사 열기'));
        expect(semantics('상세 뒤로'), findsOneWidget);
        expect(semantics('상세 닫기'), findsNothing);
        await closeApp(tester, bed);
      });

      testWidgets('§5.5 A27 상세 뒤로는 한 단계씩 돌아가고 바닥에서 한 번 더 누르면 닫힌다', (
        tester,
      ) async {
        final bed = await openApp(tester, size: size);
        await openRow(tester, '장보기');
        await tapAt(tester, semantics('하위 조사 열기'));
        await tapAt(tester, semantics('하위 비교 열기'));
        expect(titleText(tester), '비교');
        await tapAt(tester, semantics('상세 뒤로'));
        expect(titleText(tester), '조사');
        await tapAt(tester, semantics('상세 뒤로'));
        expect(titleText(tester), '장보기');
        expect(detailRoot, findsOneWidget);
        await closeApp(tester, bed);
      });

      testWidgets('§5.5 A27 Esc 는 한 단계씩 돌아가고 바닥에서만 상세를 닫는다', (tester) async {
        final bed = await openApp(tester, size: size);
        await openRow(tester, '장보기');
        await tapAt(tester, semantics('하위 조사 열기'));
        await tapAt(tester, semantics('하위 비교 열기'));
        await pressEscape(tester);
        expect(titleText(tester), '조사');
        await pressEscape(tester);
        expect(titleText(tester), '장보기');
        expect(detailRoot, findsOneWidget);
        await pressEscape(tester);
        await afterClose(tester);
        expect(detailRoot, findsNothing);
        await closeApp(tester, bed);
      });

      if (size.width < 1200) {
        testWidgets('§5.5 A27 시스템 뒤로가기도 한 단계씩 돌아가고 바닥에서만 닫는다', (tester) async {
          final bed = await openApp(tester, size: size);
          await openRow(tester, '장보기');
          await tapAt(tester, semantics('하위 조사 열기'));
          await tester.binding.handlePopRoute();
          await afterClose(tester);
          expect(detailRoot, findsOneWidget);
          expect(titleText(tester), '장보기');
          await tester.binding.handlePopRoute();
          await afterClose(tester);
          expect(detailRoot, findsNothing);
          await closeApp(tester, bed);
        });
      }

      testWidgets(
        '§5.5 A27 하위로 들어갈 때 예약된 저장만 바로 실행된다 (시계를 돌리지 않아도 부모 변경이 저장돼 있다)',
        (tester) async {
          final bed = await openApp(tester, size: size);
          await openRow(tester, '장보기');
          await tester.enterText(detailTitleField, '장보기 수정');
          await tester.pump();
          await tapAt(tester, semantics('하위 조사 열기'));
          final rows = await rowsOf(tester, bed);
          expect(rows.firstWhere((r) => r['id'] == 't1')['title'], '장보기 수정');
          await tapAt(tester, semantics('상세 뒤로'));
          expect(titleText(tester), '장보기 수정');
          await closeApp(tester, bed);
        },
      );
    });
  }

  testWidgets('§5.5 A27 V15 하위로 들어갈 때는 정리 판정을 하지 않는다 (새 빈 부모가 하위를 가진 채 남는다)', (
    tester,
  ) async {
    final bed = await openApp(tester, size: const Size(500, 900));
    await openRow(tester, '장보기');
    await tapAt(tester, semantics('상세 더보기'));
    await tapAt(tester, semantics('더 보기'));
    await tapAt(tester, semantics('저장 후 추가'));
    // 새 빈 행의 상세. 여기서 하위 할 일을 더한다 (빠른 추가 → 제목이 있는 하위).
    await tapAt(tester, semantics('하위 할일 추가'));
    await tester.enterText(
      find.descendant(of: semantics('빠른 추가'), matching: find.byType(TextField)),
      '하위 하나',
    );
    await tester.tap(find.byIcon(Icons.arrow_upward));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
    // 단추로 닫히면 부모에 남는다 (§5.5, Q248). 하위 줄로 들어간다.
    await tapAt(tester, semantics('하위 하위 하나 열기'));
    expect(titleText(tester), '하위 하나');
    final purges = bed.harness.remote.rpcCalls
        .where((c) => c.name == 'purge_tasks')
        .length;
    expect(purges, 0, reason: '들어가는 길에서는 정리 판정이 없다');
    final rows = await rowsOf(tester, bed);
    expect(
      rows.where((r) => r['title'] == ''),
      hasLength(1),
      reason: '빈 부모는 그대로',
    );
    await closeApp(tester, bed);
  });

  testWidgets('§5.5 A27 시트를 끌어 내려 닫으면 모든 단계를 한꺼번에 떠나고 기존 할 일은 지워지지 않는다', (
    tester,
  ) async {
    final bed = await openApp(tester, size: const Size(500, 900));
    await openRow(tester, '장보기');
    await tapAt(tester, semantics('하위 조사 열기'));
    await tester.drag(
      find.byKey(const Key('detail-drag-strip')),
      const Offset(0, 300),
    );
    await afterClose(tester);
    expect(detailRoot, findsNothing);
    final rows = await rowsOf(tester, bed);
    expect(rows.map((r) => r['id']), containsAll(['t1', 'c1', 'c2']));
    expect(rows.where((r) => r['deleted_at'] != null), isEmpty);
    await closeApp(tester, bed);
  });
}
