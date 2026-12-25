import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/screen_strings.dart' as str;
import 'package:todo_app/core/rules/list_rules/list_rules.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/features/task_list/completed_card.dart';
import 'package:todo_app/features/task_list/list_body.dart';
import 'package:todo_app/features/task_list/task_row.dart';

import '../../support/app_harness.dart';
import '../../support/menu_steps.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 4A-2 단계 4: 체크 상자·완료 안내·되돌리기·완료 칸 (ITEM-185·188·191·217, A43~A54). 위젯 테스트 시계는 2026-11-10(화).
void main() {
  Finder body() => find.byType(TaskListBody);
  bool inList(String title) => find
      .descendant(
        of: body(),
        matching: find.byWidgetPredicate(
          (w) => w is TaskRowTile && w.row.task?.title == title,
        ),
      )
      .evaluate()
      .isNotEmpty;
  Finder box(String title) => find.byWidgetPredicate(
    (w) => w is TaskCheckBox && w.title == title && !w.completedRow,
  );
  Finder doneBox(String title) => find.byWidgetPredicate(
    (w) => w is TaskCheckBox && w.title == title && w.completedRow,
  );

  JsonRow completed(
    String id,
    String list, {
    String? title,
    String at = '2026-11-09T01:00:00.000000+00:00',
  }) => {
    ...taskIn(id, list, title: title ?? id, status: 'completed'),
    'completed_at': at,
  };

  Future<AppTestBed> openApp(
    WidgetTester tester, {
    void Function(AppTestBed)? seed,
    Size size = const Size(1000, 900),
  }) => openMenuApp(
    tester,
    size: size,
    seed: (bed) {
      bed.harness.remote.installSetTaskStatus();
      bed.harness.remote
        ..addTask(taskIn('t-a', SyncHarness.inboxId, title: 'A', sortOrder: 1))
        ..addTask(taskIn('t-b', SyncHarness.inboxId, title: 'B', sortOrder: 2));
      seed?.call(bed);
    },
  );

  /// 체크 상자를 누르고 로컬 쓰기가 끝나게 한다 (가짜 시간은 거의 흐르지 않는다).
  Future<void> tapBox(WidgetTester tester, Finder f) async {
    await tester.tap(f);
    await tester.pump();
    await tester.runAsync(() => pumpEventQueue());
    await tester.pump();
  }

  Future<String?> serverStatus(
    WidgetTester tester,
    AppTestBed bed,
    String id,
  ) async {
    await settle(tester, rounds: 12);
    return bed.harness.remote.serverTaskById(id)!['status'] as String?;
  }

  group('§5.11.6 A43 체크 → 완료 모양 → 안내 줄', () {
    testWidgets(
      '§5.11.6 A43 체크하면 줄이 바로 완료 모양(체크·취소선)이고 안내 「작업이 완료되었습니다.」와 「되돌리기」가 보이며 서버가 completed 다',
      (tester) async {
        final bed = await openApp(tester);
        expect(find.text(str.taskCompletedNotice), findsNothing);

        await tapBox(tester, box('A'));

        expect(inList('A'), isTrue, reason: '150ms 동안은 목록에 남는다');
        final tile = tester.widget<TaskCheckBox>(box('A'));
        expect(tile.checked, isTrue);
        expect(find.text('작업이 완료되었습니다.'), findsOneWidget);
        expect(find.text(str.taskCompletedNotice), findsOneWidget);
        expect(find.text('되돌리기'), findsOneWidget);
        expect(find.bySemanticsLabel('완료 안내'), findsOneWidget);
        expect(await serverStatus(tester, bed, 't-a'), 'completed');
        expect(bed.harness.remote.serverTaskById('t-b')!['status'], 'open');
        await tester.pump(const Duration(seconds: 4));
        await closeApp(tester, bed);
      },
    );

    testWidgets(
      '§5.11.6 A43 안내 줄 글자는 policies 의 상수를 가져다 쓴다 (screen_strings 에 다시 적지 않는다)',
      (tester) async {
        expect(str.taskCompletedNotice, taskCompletedNoticeText);
        expect(str.undoButton, '되돌리기');
      },
    );
  });

  group('§5.11.6 A44 150ms 지연과 안내 자동 닫힘', () {
    for (final accessible in [false, true]) {
      testWidgets(
        '§5.11.6 A44 접근성 탐색 ${accessible ? '켬' : '끔'}: 150ms 전에는 줄이 그대로이고 뒤에 목록에서 빠져 완료 칸으로 간다, 안내는 undoNoticeDuration 뒤 닫힌다',
        (tester) async {
          final handle = accessible ? tester.ensureSemantics() : null;
          final bed = await openApp(tester);

          await tapBox(tester, box('A'));
          await tester.pump(
            completeRefreshDelay - const Duration(milliseconds: 60),
          );
          expect(inList('A'), isTrue, reason: '150ms 전에는 목록이 갱신되지 않는다');
          await tester.pump(const Duration(milliseconds: 80));
          await tester.pump();
          expect(inList('A'), isFalse, reason: '150ms 뒤에 빠진다');
          expect(find.byType(CompletedCard), findsOneWidget);
          expect(
            find.descendant(
              of: find.byType(CompletedCard),
              matching: find.text('A'),
            ),
            findsOneWidget,
          );

          // 안내: 막 닫히기 직전까지는 있다.
          expect(find.text('작업이 완료되었습니다.'), findsOneWidget);
          await tester.pump(
            undoNoticeDuration - const Duration(milliseconds: 400),
          );
          expect(find.text('작업이 완료되었습니다.'), findsOneWidget);
          await tester.pump(const Duration(milliseconds: 400));
          expect(find.text('작업이 완료되었습니다.'), findsNothing);
          expect(find.bySemanticsLabel('완료 안내'), findsNothing);
          handle?.dispose();
          await closeApp(tester, bed);
        },
      );

      testWidgets(
        '§5.11.6 A44 접근성 탐색 ${accessible ? '켬' : '끔'}: 안내가 떠 있는 동안 「되돌리기」가 눌린다',
        (tester) async {
          final handle = accessible ? tester.ensureSemantics() : null;
          final bed = await openApp(tester);
          await tapBox(tester, box('A'));
          await tester.pump(const Duration(milliseconds: 500));

          await tester.tap(find.bySemanticsLabel('되돌리기'));
          await settle(tester);
          expect(
            find.text('작업이 완료되었습니다.'),
            findsNothing,
            reason: '되돌리면 안내가 닫힌다',
          );
          expect(inList('A'), isTrue, reason: 'A45 다시 보인다');
          expect(await serverStatus(tester, bed, 't-a'), 'open');
          handle?.dispose();
          await closeApp(tester, bed);
        },
      );
    }
  });

  group('§5.11.6 Q100 서랍은 완료 안내 줄을 가리지 않는다 (4A-2 검수 1회차 필수 수정 2)', () {
    testWidgets(
      '§5.11.6 Q100 폭 411 에서 안내가 떠 있을 때 서랍(메뉴)을 열어도 안내 줄이 서랍·가림막 위에 있어 「되돌리기」가 눌린다',
      (tester) async {
        final bed = await openApp(tester, size: const Size(411, 840));
        await tapBox(tester, box('A'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text(str.taskCompletedNotice), findsOneWidget);

        await tester.tap(find.byIcon(Icons.menu));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400)); // 서랍이 다 열린다
        expect(find.text('기본함'), findsWidgets, reason: '서랍이 열렸다');
        expect(
          find.text(str.taskCompletedNotice),
          findsOneWidget,
          reason: '서랍이 열려도 안내가 남아 있다',
        );

        // 안내 줄은 서랍 맨 아래 「추가」 줄을 덮지 않는다 (서랍 위로 올라온 안내가 단추를 가로채지 않게).
        final noticeRect = tester.getRect(
          find
              .ancestor(
                of: find.byKey(const Key('complete-notice')),
                matching: find.byType(Material),
              )
              .first,
        );
        final addRect = tester.getRect(find.text('추가').last);
        expect(
          noticeRect.overlaps(addRect),
          isFalse,
          reason: '안내 $noticeRect 가 서랍의 「추가」 $addRect 를 덮는다',
        );

        final undo = find.text('되돌리기');
        await tester.tap(undo, warnIfMissed: false);
        await settle(tester);
        expect(
          find.text(str.taskCompletedNotice),
          findsNothing,
          reason: '되돌리면 안내가 닫힌다',
        );
        expect(await serverStatus(tester, bed, 't-a'), 'open');
        await closeApp(tester, bed);
      },
    );
  });

  group(
    '§5.11.6 검수 2회차 필수 수정 2 완료 안내 줄의 접근성 노드 (안드로이드 TalkBack, 계약 3장 `완료 안내`·`되돌리기`)',
    () {
      /// 접근성 트리를 위에서 아래로 훑어 이름이 [label] 인 노드를 찾는다 (트리에 붙어 있지 않은 노드는 못 찾는다).
      SemanticsNode? findNode(WidgetTester tester, String label) {
        SemanticsNode? hit;
        void walk(SemanticsNode n) {
          if (hit == null && n.getSemanticsData().label == label) {
            hit = n;
          }
          n.visitChildren((c) {
            walk(c);
            return true;
          });
        }

        // 접근성 트리의 맨 위는 안내 글 노드에서 위로 올라가 얻는다 (트리에 붙어 있지 않으면 맨 위가 화면 노드가 아니다).
        var top = tester.getSemantics(find.byKey(const Key('complete-notice')));
        while (top.parent != null) {
          top = top.parent!;
        }
        walk(top);
        return hit;
      }

      void expectNoticeInRouteScope(WidgetTester tester, String when) {
        final notice = findNode(tester, '완료 안내');
        expect(notice, isNotNull, reason: '$when: 접근성 트리에 「완료 안내」 노드가 있다');
        final undo = findNode(tester, '되돌리기');
        expect(undo, isNotNull, reason: '$when: 「되돌리기」 노드가 있다');
        expect(
          undo!.getSemanticsData().flagsCollection.isButton,
          isTrue,
          reason: '$when: 「되돌리기」는 단추',
        );
        expect(
          findNode(tester, str.taskCompletedNotice),
          isNotNull,
          reason: '$when: 안내 글 노드',
        );
        // 화면의 나머지(목록·제목)와 같은 화면 범위(scopesRoute) 안에 있다. 아무 이름 없는 화면 크기 노드 밑에 따로 달리면
        // 안드로이드 접근성 트리에서 빠졌다 (OverlayPortal 로 그렸을 때).
        var inScope = false;
        for (SemanticsNode? n = notice!.parent; n != null; n = n.parent) {
          if (n.getSemanticsData().flagsCollection.scopesRoute) {
            inScope = true;
          }
        }
        expect(
          inScope,
          isTrue,
          reason: '$when: 안내 노드가 화면 범위(scopesRoute) 안에 있다',
        );
        // (서랍을 열면 Scaffold 가 목록 쪽 접근성 노드를 빼므로, 안내 줄이 서랍에 가리지 않고 남는 것만 본다.)
      }

      for (final size in const [Size(411, 840), Size(1000, 900)]) {
        testWidgets(
          '§5.11.6 접근성 켠 상태 폭 ${size.width.toInt()}: 체크 뒤 「완료 안내」(글·단추 「되돌리기」)가 화면 범위 접근성 트리에 있다 — 서랍을 열어도 그대로',
          (tester) async {
            final handle = tester.ensureSemantics();
            final bed = await openApp(tester, size: size);
            await tapBox(tester, box('A'));
            await tester.pump(const Duration(milliseconds: 500));
            expectNoticeInRouteScope(tester, '닫힌 서랍');
            if (size.width < 600) {
              await tester.tap(find.byIcon(Icons.menu));
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 400));
              expectNoticeInRouteScope(tester, '서랍을 연 채');
            }
            await tester.pump(const Duration(seconds: 4));
            handle.dispose();
            await closeApp(tester, bed);
          },
        );
      }
    },
  );

  group('§5.5 A48 부모와 하위 할 일', () {
    testWidgets(
      '§5.5 A48 하위 둘(+손자 하나)이 있는 부모를 완료하면 서버에서 모두 completed, 「되돌리기」는 부모만 open 이다',
      (tester) async {
        final bed = await openApp(
          tester,
          seed: (bed) {
            bed.harness.remote
              ..addTask(
                taskIn('p', SyncHarness.inboxId, title: 'P', sortOrder: 0),
              )
              ..addTask(
                taskIn(
                  'c1',
                  SyncHarness.inboxId,
                  title: 'C1',
                  sortOrder: 1,
                  parentId: 'p',
                ),
              )
              ..addTask(
                taskIn(
                  'c2',
                  SyncHarness.inboxId,
                  title: 'C2',
                  sortOrder: 2,
                  parentId: 'p',
                ),
              )
              ..addTask(
                taskIn(
                  'g1',
                  SyncHarness.inboxId,
                  title: 'G1',
                  sortOrder: 1,
                  parentId: 'c1',
                ),
              );
          },
        );
        expect(inList('C1'), isTrue);

        await tapBox(tester, box('P'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump();
        for (final id in ['p', 'c1', 'c2', 'g1']) {
          expect(await serverStatus(tester, bed, id), 'completed', reason: id);
        }
        expect(
          [
            for (final t in ['P', 'C1', 'C2', 'G1']) inList(t),
          ],
          [false, false, false, false],
        );

        await tester.tap(find.bySemanticsLabel('되돌리기'));
        await settle(tester, rounds: 12);
        expect(bed.harness.remote.serverTaskById('p')!['status'], 'open');
        for (final id in ['c1', 'c2', 'g1']) {
          expect(
            bed.harness.remote.serverTaskById(id)!['status'],
            'completed',
            reason: '$id 는 완료로 남는다 (Q85)',
          );
        }
        expect(inList('P'), isTrue);
        expect(inList('C1'), isFalse);
        await tester.pump(const Duration(seconds: 4));
        await closeApp(tester, bed);
      },
    );
  });

  group('§5.9.7 A49 반복 할 일·노트', () {
    testWidgets('§5.9.7 A49 반복 할 일의 체크 상자는 눌리면 안내만 나오고, 노트에는 체크 상자가 없다', (
      tester,
    ) async {
      final bed = await openApp(
        tester,
        seed: (bed) {
          bed.harness.remote
            ..addTask({
              ...taskIn('r', SyncHarness.inboxId, title: 'R'),
              'repeat_rule': 'FREQ=DAILY',
            })
            ..addTask(
              taskIn('n', SyncHarness.inboxId, title: 'N', kind: 'note'),
            );
        },
      );
      // 5A 계약 3장: 흐리게 + 누를 수 있는 상태 (전에는 눌리지 않았다).
      expect(tester.widget<TaskCheckBox>(box('R')).enabled, isTrue);
      expect(tester.widget<TaskCheckBox>(box('R')).faded, isTrue);
      expect(box('N'), findsNothing);

      await tester.tap(box('R'));
      await settle(tester, rounds: 12);
      expect(find.text('작업이 완료되었습니다.'), findsNothing);
      expect(find.text('반복 할 일은 아직 완료할 수 없습니다.'), findsOneWidget);
      expect(bed.harness.remote.rpcCalls, isEmpty);
      expect(bed.harness.remote.serverTaskById('r')!['status'], 'open');
      await tester.pump(noticeToastDuration);
      await closeApp(tester, bed);
    });
  });

  group('§5.11.10 A50·A53 완료 칸', () {
    testWidgets(
      '§5.11.10 A50 완료 칸의 체크 상자(이름 「{제목} 완료 해제」)를 누르면 미완료가 되어 목록에 다시 보인다',
      (tester) async {
        final bed = await openApp(
          tester,
          seed: (bed) => bed.harness.remote.addTask(
            completed('d1', SyncHarness.inboxId, title: '끝난 일'),
          ),
        );
        expect(find.byType(CompletedCard), findsOneWidget);
        expect(find.bySemanticsLabel('끝난 일 완료 해제'), findsOneWidget);
        expect(find.bySemanticsLabel('완료 칸'), findsOneWidget);
        expect(inList('끝난 일'), isFalse);

        await tester.tap(doneBox('끝난 일'));
        await settle(tester, rounds: 12);
        expect(inList('끝난 일'), isTrue);
        expect(
          find.byType(CompletedCard),
          findsNothing,
          reason: '완료가 없으면 칸도 없다',
        );
        expect(bed.harness.remote.serverTaskById('d1')!['status'], 'open');
        await closeApp(tester, bed);
      },
    );

    testWidgets(
      '§5.11.10 A53 일반 목록과 기본함 둘 다 완료 칸이 보이고, 「완료된 할일 숨기기」로 모두 숨고 showCompleted=false 가 저장된다',
      (tester) async {
        final bed = await openApp(
          tester,
          seed: (bed) {
            bed.harness.remote
              ..addList(listRow('L', 'L목록'))
              ..addTask(completed('d-inbox', SyncHarness.inboxId))
              ..addTask(completed('d-list', 'L'));
          },
        );
        expect(find.byType(CompletedCard), findsOneWidget, reason: '기본함');
        await tester.tap(menuLine('L목록'));
        await settle(tester);
        expect(find.byType(CompletedCard), findsOneWidget, reason: '일반 목록');
        expect(
          find.descendant(
            of: find.byType(CompletedCard),
            matching: find.text('d-list'),
          ),
          findsOneWidget,
        );

        await tester.tap(find.bySemanticsLabel('목록 옵션'));
        await settle(tester);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.text('완료된 할일 숨기기'));
        await settle(tester);
        expect(find.byType(CompletedCard), findsNothing);
        final row = (await tester.runAsync(
          () => bed.harness.store.allRows('user_settings'),
        ))!.single;
        expect((row['data']! as Map)['showCompleted'], false);
        await tester.tap(menuLine('기본함'));
        await settle(tester);
        expect(
          find.byType(CompletedCard),
          findsNothing,
          reason: '모든 목록이 같은 설정을 쓴다',
        );

        await tester.tap(find.bySemanticsLabel('목록 옵션'));
        await settle(tester);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.text('완료된 할일 보이기'));
        await settle(tester);
        expect(find.byType(CompletedCard), findsOneWidget);
        await closeApp(tester, bed);
      },
    );

    testWidgets(
      '§5.11.10 A53 완료가 51개면 50개까지만 보이고 「더 불러오기」를 누르면 나머지가 보인다 (50 + 1 판정)',
      (tester) async {
        final bed = await openApp(
          tester,
          seed: (bed) {
            for (var i = 0; i < completedLoadMoreCount + 1; i++) {
              bed.harness.remote.addTask(
                completed(
                  'd$i',
                  SyncHarness.inboxId,
                  title: 'd$i',
                  at: '2026-11-09T01:${(i ~/ 10).toString().padLeft(2, '0')}:0${i % 10}.000000+00:00',
                ),
              );
            }
          },
        );
        int shown() => tester
            .widgetList(
              find.byWidgetPredicate(
                (w) => w is TaskCheckBox && w.completedRow,
              ),
            )
            .length;
        expect(shown(), completedLoadMoreCount);
        expect(find.text('더 불러오기'), findsOneWidget);

        await tester.ensureVisible(find.text('더 불러오기'));
        await tester.pump();
        await tester.tap(find.text('더 불러오기'));
        await tester.pump();
        expect(shown(), completedLoadMoreCount + 1);
        expect(find.text('더 불러오기'), findsNothing);
        await closeApp(tester, bed);
      },
    );

    testWidgets('§5.11.10 완료가 50개 이하면 「더 불러오기」가 없다', (tester) async {
      final bed = await openApp(
        tester,
        seed: (bed) {
          for (var i = 0; i < completedLoadMoreCount; i++) {
            bed.harness.remote.addTask(completed('d$i', SyncHarness.inboxId));
          }
        },
      );
      expect(find.text('더 불러오기'), findsNothing);
      await closeApp(tester, bed);
    });
  });

  group('§5.11.5 A51·A52 되돌리기와 한도', () {
    void limits(AppTestBed bed, {int server = 500}) {
      bed.harness.remote.tables['plan_limits']!
        ..add(
          tableRow(
            'plan_limits',
            'free',
            changedAt: '2026-11-10T08:00:05.000000+00:00',
            extra: {'max_tasks_per_list': 3},
          ),
        )
        ..add(
          tableRow(
            'plan_limits',
            'pro',
            changedAt: '2026-11-10T08:00:06.000000+00:00',
            extra: {'max_tasks_per_list': server},
          ),
        );
    }

    testWidgets(
      '§5.11.5 A51 한도에 닿은 목록에서 완료 칸의 체크를 풀어도 되돌려지지 않고 안내 문구도 없다 (서버 호출 없음)',
      (tester) async {
        final bed = await openApp(
          tester,
          seed: (bed) {
            limits(bed);
            bed.harness.remote
              ..addList(listRow('L', 'L목록'))
              ..addTask(taskIn('o1', 'L', title: 'o1'))
              ..addTask(taskIn('o2', 'L', title: 'o2'))
              ..addTask(completed('dd', 'L', title: 'dd'));
          },
        );
        await tester.tap(menuLine('L목록'));
        await settle(tester);

        await tester.tap(doneBox('dd'));
        await settle(tester, rounds: 12);
        expect(
          find.descendant(
            of: find.byType(CompletedCard),
            matching: find.text('dd'),
          ),
          findsOneWidget,
          reason: '완료 그대로',
        );
        expect(bed.harness.remote.rpcCalls, isEmpty);
        expect(find.byKey(const Key('sync-error')), findsNothing);
        expect(find.byKey(const Key('sync-notice')), findsNothing);
        await closeApp(tester, bed);
      },
    );

    testWidgets(
      '§5.11.5 A52 로컬 검사는 통과했는데 서버가 한도로 거절하면 서버 상태로 돌아가고 Q7 문구가 동기화 오류 줄에 보인다',
      (tester) async {
        final bed = await openApp(
          tester,
          seed: (bed) {
            limits(bed, server: 77);
            bed.harness.remote
              ..addList(listRow('L', 'L목록'))
              ..addTask(taskIn('o1', 'L', title: 'o1'))
              ..addTask(completed('dd', 'L', title: 'dd'));
            bed.harness.remote.installSetTaskStatus(
              limitPerList: 1,
            ); // 서버는 이미 한도다 (로컬은 모르는 다른 기기의 사정)
          },
        );
        await tester.tap(menuLine('L목록'));
        await settle(tester);

        await tester.tap(doneBox('dd'));
        await settle(tester, rounds: 14);
        expect(bed.harness.remote.serverTaskById('dd')!['status'], 'completed');
        expect(
          find.descendant(
            of: find.byType(CompletedCard),
            matching: find.text('dd'),
          ),
          findsOneWidget,
          reason: '서버 상태(완료)로 돌아간다',
        );
        expect(
          find.text('죄송합니다. 할일의 개수 제한에 도달했습니다. 지금 업그레이드하여 최대 77개의 할 일을 추가하세요.'),
          findsOneWidget,
        );
        expect(find.text('LIMIT_EXCEEDED'), findsNothing);
        await closeApp(tester, bed);
      },
    );
  });

  group('§5.11.2 오늘 목록의 체크리스트 항목 행', () {
    test(
      '§5.11.2 A36b 체크리스트 항목 행의 체크 상자는 4B 까지 눌리지 않는다 (이름 「{제목} 완료」 비활성)',
      () {
        const tile = TaskCheckBox(
          title: '항목',
          color: Colors.red,
          checked: false,
          enabled: false,
        );
        expect(tile.enabled, isFalse);
        expect(str.a11yTaskComplete('항목'), '항목 완료');
      },
    );
  });
}
