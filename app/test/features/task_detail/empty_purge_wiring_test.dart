import 'package:flutter/services.dart' show LogicalKeyboardKey, TextInputAction;
import 'package:flutter/widgets.dart' show Key, Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/remote.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/menu_steps.dart';
import '../../support/sync_harness.dart';

/// 새로 만든 빈 할 일의 정리가 「상세에서 빠진다」 한 곳에서 돈다 (spec §5.2, H-b·H-r, 4B-2 A11~A14·V15·V17).
/// 정리는 서버로 `purge_tasks`(`p_empty_task_only: true`) 한 번으로 나간다 (00 §8.1).
void main() {
  Future<AppTestBed> openApp(
    WidgetTester tester, {
    Size size = const Size(500, 900),
    void Function(AppTestBed bed)? seed,
  }) => openDetailApp(
    tester,
    size: size,
    seed: (b) {
      b.harness.remote.installPurgeTasks();
      seed?.call(b);
    },
  );

  Future<void> tapAt(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
  }

  Future<void> saveAndAdd(WidgetTester tester) async {
    await tapAt(tester, semantics('상세 더보기'));
    await tapAt(tester, semantics('더 보기'));
    await tapAt(tester, semantics('저장 후 추가'));
  }

  Future<void> afterClose(WidgetTester tester) async {
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester, rounds: 10);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await settle(tester);
  }

  Future<void> escapeAndWait(WidgetTester tester) async {
    await pressEscape(tester);
    await afterClose(tester);
  }

  Future<List<JsonRow>> rowsOf(WidgetTester tester, AppTestBed bed) async =>
      (await tester.runAsync(() => bed.harness.localTasks()))!;

  List<JsonRow> blanks(List<JsonRow> rows) =>
      rows.where((r) => r['title'] == '' && r['deleted_at'] == null).toList();

  int purgeCalls(AppTestBed bed) =>
      bed.harness.remote.rpcCalls.where((c) => c.name == 'purge_tasks').length;

  // 틀마다 쓸 수 있는 닫는 길.
  final closers =
      <String, Map<String, Future<void> Function(WidgetTester, AppTestBed)>>{
        '아래 시트(500)': {
          'Esc': (t, b) => escapeAndWait(t),
          '시스템 뒤로가기': (t, b) async {
            await t.binding.handlePopRoute();
            await afterClose(t);
          },
          '가림막 누르기': (t, b) async {
            await t.tapAt(const Offset(250, 100));
            await afterClose(t);
          },
          '시트 끌어 내리기(V15)': (t, b) async {
            await t.drag(
              find.byKey(const Key('detail-drag-strip')),
              const Offset(0, 300),
            );
            await afterClose(t);
          },
        },
        '가운데 팝업(900)': {
          'Esc': (t, b) => escapeAndWait(t),
          '시스템 뒤로가기': (t, b) async {
            await t.binding.handlePopRoute();
            await afterClose(t);
          },
          '가림막 누르기': (t, b) async {
            await t.tapAt(const Offset(5, 5));
            await afterClose(t);
          },
        },
        '오른쪽 패널(1400)': {
          'Esc': (t, b) => escapeAndWait(t),
          '상세 닫기 단추': (t, b) async {
            await t.tap(semantics('상세 닫기'));
            await afterClose(t);
          },
          '다른 행 열기(갈아 끼우기)': (t, b) async {
            await t.tap(semantics('책 반납 열기'));
            await afterClose(t);
          },
        },
      };
  const sizes = {
    '아래 시트(500)': Size(500, 900),
    '가운데 팝업(900)': Size(900, 900),
    '오른쪽 패널(1400)': Size(1400, 900),
  };

  for (final frame in closers.keys) {
    for (final entry in closers[frame]!.entries) {
      testWidgets(
        '§5.2 A11 $frame ${entry.key}: 새로 만든 빈 행은 로컬에서 바로 지워지고 서버에는 purge 한 번만 나간다',
        (tester) async {
          final bed = await openApp(tester, size: sizes[frame]!);
          await openRow(tester, '장보기');
          await saveAndAdd(tester);
          expect(blanks(await rowsOf(tester, bed)), hasLength(1));
          await entry.value(tester, bed);
          final rows = await rowsOf(tester, bed);
          expect(blanks(rows), isEmpty, reason: '새 빈 행은 정리됐다');
          expect(
            rows.map((r) => r['id']),
            containsAll(['t1', 't2', 't3']),
            reason: '기존 할 일은 그대로',
          );
          expect(purgeCalls(bed), 1);
          final call = bed.harness.remote.rpcCalls.firstWhere(
            (c) => c.name == 'purge_tasks',
          );
          expect(call.args['p_empty_task_only'], true);
          await closeApp(tester, bed);
        },
      );
    }
  }

  group('§5.2 판정: 열 때 사본 + 지금 값 + 딸린 행 (Q124 H-r, Q117)', () {
    testWidgets('§5.2 A11 제목을 치면 지켜진다 (닫아도 정리되지 않는다)', (tester) async {
      final bed = await openApp(tester);
      await openRow(tester, '장보기');
      await saveAndAdd(tester);
      await tester.enterText(detailTitleField, '새 일');
      await escapeAndWait(tester);
      final rows = await rowsOf(tester, bed);
      expect(rows.where((r) => r['title'] == '새 일'), hasLength(1));
      expect(purgeCalls(bed), 0);
      await closeApp(tester, bed);
    });

    testWidgets('§5.2 A11 쳤다가 모두 지우면 다시 빈 것이므로 정리된다 (열 때 사본이 비어 있었다)', (
      tester,
    ) async {
      final bed = await openApp(tester);
      await openRow(tester, '장보기');
      await saveAndAdd(tester);
      await tester.enterText(detailTitleField, '잠깐');
      await advanceApp(tester, bed, const Duration(milliseconds: 600));
      await tester.enterText(detailTitleField, '');
      await escapeAndWait(tester);
      expect(blanks(await rowsOf(tester, bed)), isEmpty);
      expect(purgeCalls(bed), 1);
      await closeApp(tester, bed);
    });

    testWidgets('§5.2 A11 공백 한 칸만 있으면 빈 것이 아니다 (엄격하게 비었을 때만 정리)', (
      tester,
    ) async {
      final bed = await openApp(tester);
      await openRow(tester, '장보기');
      await saveAndAdd(tester);
      await tester.enterText(detailTitleField, ' ');
      await escapeAndWait(tester);
      final rows = await rowsOf(tester, bed);
      expect(rows.where((r) => r['title'] == ' '), hasLength(1));
      expect(purgeCalls(bed), 0);
      await closeApp(tester, bed);
    });

    testWidgets('§5.2 A11 본문만 쓰면 지켜진다 (ITEM-143 제목 없이 본문)', (tester) async {
      final bed = await openApp(tester);
      await openRow(tester, '장보기');
      await saveAndAdd(tester);
      await tester.enterText(detailBodyField, '본문만');
      await escapeAndWait(tester);
      final rows = await rowsOf(tester, bed);
      expect(rows.where((r) => r['content'] == '본문만'), hasLength(1));
      expect(purgeCalls(bed), 0);
      await closeApp(tester, bed);
    });

    testWidgets('§5.2 Q117 하위 할 일이 딸려 있으면 비어 있어도 지켜진다', (tester) async {
      final bed = await openApp(tester);
      await openRow(tester, '장보기');
      await saveAndAdd(tester);
      final id = blanks(await rowsOf(tester, bed)).single['id']! as String;
      await tester.runAsync(() async {
        await bed.harness.engine.createTask('하위', parentId: id);
      });
      await settle(tester);
      await escapeAndWait(tester);
      final rows = await rowsOf(tester, bed);
      expect(
        rows.where((r) => r['id'] == id),
        hasLength(1),
        reason: '새 행이 남는다',
      );
      expect(purgeCalls(bed), 0);
      await closeApp(tester, bed);
    });

    testWidgets(
      '§5.2 V17 열자마자 닫기: 저장 후 추가를 누른 채 만드는 도중에 Esc 로 닫아도 새 행은 정리되고 서버에도 남지 않는다 (경쟁)',
      (tester) async {
        final bed = await openApp(tester);
        await openRow(tester, '장보기');
        await tapAt(tester, semantics('상세 더보기'));
        await tapAt(tester, semantics('더 보기'));
        await tester.tap(semantics('저장 후 추가'));
        // 안쪽 시트가 닫혀 「저장 후 추가」가 돌기 시작하지만, 메모리 DB 의 쓰기는 `runAsync` 밖에서는 끝나지 않는다 (만드는 도중).
        await tester.pump(const Duration(milliseconds: 600));
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump(const Duration(milliseconds: 600));
        await afterClose(tester);
        await afterClose(tester);
        expect(detailRoot, findsNothing, reason: '상세는 닫혔다');
        expect(
          blanks(await rowsOf(tester, bed)),
          isEmpty,
          reason: '로컬에 빈 행이 남지 않는다',
        );
        expect(
          bed.harness.remote.serverTasks.where((t) => t['title'] == ''),
          isEmpty,
          reason: '서버에도 남지 않는다',
        );
        expect(purgeCalls(bed), 1);
        await closeApp(tester, bed);
      },
    );

    testWidgets(
      '§5.2 A11 「저장 후 추가」를 이어서 두 번 누르면 비워 둔 첫 새 행은 두 번째를 만들 때 정리되고 마지막 하나만 남는다',
      (tester) async {
        final bed = await openApp(tester);
        await openRow(tester, '장보기');
        await saveAndAdd(tester);
        await saveAndAdd(tester);
        await settle(tester, rounds: 10);
        expect(
          blanks(await rowsOf(tester, bed)),
          hasLength(1),
          reason: '열린 마지막 새 행만 남는다',
        );
        expect(purgeCalls(bed), 1);
        await escapeAndWait(tester);
        expect(blanks(await rowsOf(tester, bed)), isEmpty);
        expect(purgeCalls(bed), 2);
        await closeApp(tester, bed);
      },
    );
  });

  group('§5.2 날짜·반복만 정한 새 할 일은 남는다 [추정] (검토 중2)', () {
    Future<void> pickDate(WidgetTester tester) async {
      await tapAt(tester, semantics('날짜 및 주의사항'));
      await tapAt(tester, semantics('11월 13일'));
      await tapAt(tester, semantics('저장'));
    }

    for (final (frame, size) in const [
      ('아래 시트(500)', Size(500, 900)),
      ('오른쪽 패널(1400)', Size(1400, 900)),
    ]) {
      testWidgets('§5.2 §5.6 날짜만 정하고 제목 없이 닫으면 영구 삭제하지 않는다 $frame', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        final bed = await openApp(tester, size: size);
        await openRow(tester, '장보기');
        await saveAndAdd(tester);
        await pickDate(tester);
        await escapeAndWait(tester);

        final kept = blanks(await rowsOf(tester, bed)).single;
        expect('${kept['start_local']}', startsWith('2026-11-13'));
        expect(purgeCalls(bed), 0);
        final server = bed.harness.remote.serverTasks.singleWhere(
          (t) => t['title'] == '',
        );
        expect('${server['start_local']}', startsWith('2026-11-13'));
        await closeApp(tester, bed);
        handle.dispose();
      });
    }
  });

  group('§5.2 A12 기존 할 일은 어떤 경우에도 정리로 지워지지 않는다 (H-r)', () {
    for (final frame in closers.keys) {
      for (final entry in closers[frame]!.entries) {
        testWidgets(
          '§5.2 A12 $frame ${entry.key}: 제목·본문을 모두 지운 기존 할 일도 그대로 남는다',
          (tester) async {
            final bed = await openApp(tester, size: sizes[frame]!);
            await openRow(tester, '장보기');
            await tester.enterText(detailTitleField, '');
            await tester.enterText(detailBodyField, '');
            await entry.value(tester, bed);
            final rows = await rowsOf(tester, bed);
            expect(
              rows.where((r) => r['id'] == 't1'),
              hasLength(1),
              reason: '기존 행은 지워지지 않는다',
            );
            expect(
              rows.firstWhere((r) => r['id'] == 't1')['deleted_at'],
              isNull,
            );
            expect(purgeCalls(bed), 0);
            await closeApp(tester, bed);
          },
        );
      }
    }

    testWidgets('§5.2 A12 자동 저장이 끝난 뒤 비워도, 끝나기 전에 닫아도 정리되지 않는다', (
      tester,
    ) async {
      final bed = await openApp(tester);
      await openRow(tester, '장보기');
      await tester.enterText(detailTitleField, '');
      await advanceApp(
        tester,
        bed,
        const Duration(milliseconds: 600),
      ); // 저장이 끝남
      await tester.enterText(detailBodyField, '');
      await escapeAndWait(tester); // 본문 저장은 끝나기 전
      final rows = await rowsOf(tester, bed);
      expect(rows.where((r) => r['id'] == 't1'), hasLength(1));
      expect(purgeCalls(bed), 0);
      await closeApp(tester, bed);
    });

    testWidgets('§5.2 A12 원래 비어 있던 기존 할 일(제목 ""·본문 "")을 열었다 닫아도 정리되지 않는다', (
      tester,
    ) async {
      final bed = await openApp(
        tester,
        seed: (b) => b.harness.remote.serverTaskById('t2')!
          ..['title'] = ''
          ..['content'] = '',
      );
      await openRow(tester, '제목 없음');
      await escapeAndWait(tester);
      final rows = await rowsOf(tester, bed);
      expect(rows.where((r) => r['id'] == 't2'), hasLength(1));
      expect(purgeCalls(bed), 0);
      await closeApp(tester, bed);
    });
  });

  group('§5.2 A12·A13 남은 갈래', () {
    testWidgets(
      '§5.2 A12 ⑤ 저장 후 추가로 만들고 한 글자를 넣어 남긴 행을 다시 열어 글을 모두 지우고 닫아도 남는다 (새로 만든 행 표시는 상세에서 빠질 때 끝난다)',
      (tester) async {
        final bed = await openApp(tester);
        await openRow(tester, '장보기');
        await saveAndAdd(tester);
        await tester.enterText(detailTitleField, '글');
        await escapeAndWait(tester);
        expect(semantics('글 열기'), findsOneWidget);
        await openRow(tester, '글');
        await tester.enterText(detailTitleField, '');
        await tester.enterText(detailBodyField, '');
        await escapeAndWait(tester);
        final rows = await rowsOf(tester, bed);
        expect(
          rows.where((r) => r['title'] == '' && r['deleted_at'] == null),
          hasLength(1),
          reason: '다시 연 행은 지워지지 않는다',
        );
        expect(purgeCalls(bed), 0);
        await closeApp(tester, bed);
      },
    );

    testWidgets('§5.2 A12 ②③ 제목만·본문만·딸린 행이 있는 기존 할 일의 글을 모두 지우고 닫아도 남는다', (
      tester,
    ) async {
      final bed = await openApp(
        tester,
        seed: (b) {
          b.harness.remote
            ..addTask({
              ...taskIn(
                'only-title',
                SyncHarness.inboxId,
                title: '제목만',
                sortOrder: 11,
              ),
              'content': '',
            })
            ..addTask({
              ...taskIn(
                'only-body',
                SyncHarness.inboxId,
                title: '',
                sortOrder: 12,
              ),
              'content': '본문만',
            })
            ..addTask(
              taskIn('parent', SyncHarness.inboxId, title: '부모', sortOrder: 13),
            )
            ..addTask(
              taskIn(
                'kid',
                SyncHarness.inboxId,
                title: '하위',
                sortOrder: 14,
                parentId: 'parent',
              ),
            );
        },
      );
      await openRow(tester, '제목 없음');
      await tester.enterText(detailBodyField, '');
      await escapeAndWait(tester);
      for (final title in ['제목만', '부모']) {
        await openRow(tester, title);
        await tester.enterText(detailTitleField, '');
        await tester.enterText(detailBodyField, '');
        await escapeAndWait(tester);
      }
      final ids = (await rowsOf(tester, bed)).map((r) => r['id']);
      expect(ids, containsAll(['only-title', 'only-body', 'parent', 'kid']));
      expect(purgeCalls(bed), 0);
      await closeApp(tester, bed);
    });

    testWidgets(
      '§5.2 A13 1400 패널에서 새 빈 할 일을 연 채 메뉴에서 다른 보기로 옮겨도 패널은 그대로 열려 있고, 그 뒤 Esc 로 닫을 때 정리된다 (보기 이동은 상세를 닫지 않는다)',
      (tester) async {
        final bed = await openApp(tester, size: const Size(1400, 900));
        await openRow(tester, '장보기');
        await saveAndAdd(tester);
        expect(blanks(await rowsOf(tester, bed)), hasLength(1));
        await tester.tap(menuLine('오늘'));
        await afterClose(tester);
        expect(detailRoot, findsOneWidget, reason: '보기를 옮겨도 패널은 열려 있다');
        expect(
          blanks(await rowsOf(tester, bed)),
          hasLength(1),
          reason: '아직 상세 안에 있는 새 행은 정리되지 않는다',
        );
        expect(purgeCalls(bed), 0);
        await escapeAndWait(tester);
        expect(blanks(await rowsOf(tester, bed)), isEmpty);
        expect(purgeCalls(bed), 1);
        await closeApp(tester, bed);
      },
    );

    testWidgets(
      '§5.2 A13 ④ 체크리스트로 만든 새 행에 항목을 하나 더하고 제목·본문 없이 닫아도 남는다 (딸린 행 보호)',
      (tester) async {
        final bed = await openChecklistApp(
          tester,
          seed: (b) {
            b.harness.remote.installPurgeTasks();
            seedChecklistTask(b, 'c1', '체크', ['하나'], sortOrder: 0.5);
          },
        );
        await openRow(tester, '체크');
        await saveAndAdd(tester);
        final id = blanks(await rowsOf(tester, bed)).single['id']! as String;
        expect(blanks(await rowsOf(tester, bed)).single['kind'], 'checklist');
        await tester.enterText(itemFields.last, '새 항목');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await settle(tester, rounds: 10);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await escapeAndWait(tester);
        final rows = await rowsOf(tester, bed);
        expect(
          rows.where((r) => r['id'] == id),
          hasLength(1),
          reason: '항목이 딸린 새 행은 남는다',
        );
        expect(purgeCalls(bed), 0);
        await closeApp(tester, bed);
      },
    );
  });
}
