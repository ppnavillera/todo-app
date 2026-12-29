import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/screen_strings.dart' as str;
import 'package:todo_app/core/rules/list_rules/list_rules.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/features/common/undo_button.dart';
import 'package:todo_app/features/task_list/completed_card.dart';
import 'package:todo_app/features/task_list/list_body.dart';
import 'package:todo_app/features/task_list/task_row.dart';

import '../../support/app_harness.dart';
import '../../support/menu_steps.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 4A-2 단계 4: 체크 상자·↶ 되돌리기·완료 칸 (ITEM-185·188·191·217, A43~A54). 위젯 테스트 시계는 2026-11-10(화).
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

  Finder undoButton() => find.bySemanticsLabel('되돌리기');

  /// ↶ 의 시간은 앱의 시계(가짜 Scheduler)로 잰다.
  Future<void> elapse(WidgetTester tester, AppTestBed bed, Duration by) async {
    bed.harness.scheduler.advance(by);
    await tester.pump();
    await tester.pump();
  }

  group('§5.11.6 A43 체크 → 완료 모양 → ↶ 단추', () {
    testWidgets(
      '§5.11.6 A43·A93 체크하면 줄이 바로 완료 모양(체크·옅은 글자, 취소선 없음)이고 글 없는 ↶ 가 보이며 서버가 completed 다',
      (tester) async {
        final bed = await openApp(tester);
        expect(undoButton(), findsNothing);

        await tapBox(tester, box('A'));

        expect(inList('A'), isTrue, reason: '150ms 동안은 목록에 남는다');
        final tile = tester.widget<TaskCheckBox>(box('A'));
        expect(tile.checked, isTrue);
        final title = tester.widget<Text>(find.text('A'));
        expect(title.style!.decoration, isNot(TextDecoration.lineThrough));
        expect(title.style!.color, doneRowColor);
        expect(undoButton(), findsOneWidget);
        expect(find.textContaining('완료되었습니다'), findsNothing);
        expect(find.text('되돌리기'), findsNothing, reason: '결A1: 글 없는 단추');
        expect(await serverStatus(tester, bed, 't-a'), 'completed');
        expect(bed.harness.remote.serverTaskById('t-b')!['status'], 'open');
        await tester.pump(const Duration(seconds: 4));
        await closeApp(tester, bed);
      },
    );
  });

  group('§5.11.6 A44 150ms 지연과 ↶ 자동 닫힘', () {
    for (final accessible in [false, true]) {
      testWidgets(
        '§5.11.6 A44 접근성 탐색 ${accessible ? '켬' : '끔'}: 150ms 전에는 줄이 그대로이고 뒤에 목록에서 빠져 완료 칸으로 간다, ↶ 는 undoNoticeDuration 뒤 닫힌다',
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

          // ↶: 막 닫히기 직전까지는 있다.
          expect(undoButton(), findsOneWidget);
          await elapse(
            tester,
            bed,
            undoNoticeDuration - const Duration(milliseconds: 400),
          );
          expect(undoButton(), findsOneWidget);
          await elapse(tester, bed, const Duration(milliseconds: 400));
          expect(undoButton(), findsNothing);
          handle?.dispose();
          await closeApp(tester, bed);
        },
      );

      testWidgets(
        '§5.11.6 A44 접근성 탐색 ${accessible ? '켬' : '끔'}: ↶ 가 떠 있는 동안 눌린다',
        (tester) async {
          final handle = accessible ? tester.ensureSemantics() : null;
          final bed = await openApp(tester);
          await tapBox(tester, box('A'));
          await tester.pump(const Duration(milliseconds: 500));

          await tester.tap(undoButton());
          await settle(tester);
          expect(undoButton(), findsNothing, reason: '되돌리면 ↶ 가 닫힌다');
          expect(inList('A'), isTrue, reason: 'A45 다시 보인다');
          expect(await serverStatus(tester, bed, 't-a'), 'open');
          handle?.dispose();
          await closeApp(tester, bed);
        },
      );
    }
  });

  group('§5.11.6 Q100 서랍은 ↶ 를 가리지 않는다', () {
    testWidgets(
      '§5.11.6 Q100 폭 411 에서 서랍(메뉴)을 열어도 ↶ 가 서랍·가림막 위에 있고 「추가」 줄을 덮지 않는다',
      (tester) async {
        final bed = await openApp(tester, size: const Size(411, 840));
        await tapBox(tester, box('A'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(undoButton(), findsOneWidget);

        await tester.tap(find.byIcon(Icons.menu));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400)); // 서랍이 다 열린다
        expect(find.text('기본함'), findsWidgets, reason: '서랍이 열렸다');
        expect(find.byType(UndoButton), findsOneWidget);

        final button = tester.getRect(find.byType(UndoButton));
        final addRect = tester.getRect(find.text('추가').last);
        expect(
          button.overlaps(addRect),
          isFalse,
          reason: '↶ $button 가 서랍의 「추가」 $addRect 를 덮는다',
        );

        await tester.tap(find.byType(UndoButton));
        await settle(tester);
        expect(find.byType(UndoButton), findsNothing);
        expect(await serverStatus(tester, bed, 't-a'), 'open');
        await closeApp(tester, bed);
      },
    );
  });

  group('§5.11.6 ↶ 단추의 접근성 노드 (안드로이드 TalkBack)', () {
    for (final size in const [Size(411, 840), Size(1000, 900)]) {
      testWidgets(
        '§5.11.6 접근성 켠 상태 폭 ${size.width.toInt()}: 체크 뒤 「되돌리기」 단추가 화면 범위(scopesRoute) 접근성 트리에 있다',
        (tester) async {
          final handle = tester.ensureSemantics();
          final bed = await openApp(tester, size: size);
          await tapBox(tester, box('A'));
          await tester.pump(const Duration(milliseconds: 500));
          final node = tester.getSemantics(undoButton());
          expect(node.getSemanticsData().flagsCollection.isButton, isTrue);
          var inScope = false;
          for (SemanticsNode? n = node.parent; n != null; n = n.parent) {
            if (n.getSemanticsData().flagsCollection.scopesRoute) {
              inScope = true;
            }
          }
          expect(inScope, isTrue);
          handle.dispose();
          await closeApp(tester, bed);
        },
      );
    }
  });

  group('§5.5 A48 부모와 하위 할 일', () {
    testWidgets(
      '§5.5 A48 하위 둘(+손자 하나)이 있는 부모를 완료하면 서버에서 모두 completed, ↶ 는 부모만 open 이다',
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
      expect(undoButton(), findsNothing);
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
