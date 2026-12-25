import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/features/menu/menu_panel.dart';
import 'package:todo_app/features/task_list/list_body.dart';
import 'package:todo_app/features/task_list/task_row.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/menu_steps.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 반복 할 일의 완료 막기 (5A 계약 3장·A21·A40·A41, spec §5.5). 시계는 2026-11-10(화), 기기 시간대는 서울.
void main() {
  const blocked = '반복 할 일은 아직 완료할 수 없습니다.';
  const stamp = '2026-11-10T08:00:05.000000+00:00';

  const repeating = <String, Object?>{
    'repeat_rule': 'FREQ=DAILY',
    'repeat_basis': 'preset',
    'start_local': '2026-11-10T00:00:00',
    'is_all_day': true,
    'time_zone': 'Asia/Seoul',
  };

  Future<AppTestBed> openApp(
    WidgetTester tester, {
    void Function(AppTestBed)? seed,
    Size size = const Size(1000, 1400),
  }) => openMenuApp(
    tester,
    size: size,
    seed: (bed) {
      bed.readTimeZoneName = () async => 'Asia/Seoul';
      final remote = bed.harness.remote;
      remote.installSetTaskStatus();
      remote.installChecklistRpcs();
      remote.installRepeatScope();
      seed?.call(bed);
    },
  );

  Finder box(String title) => find.descendant(
    of: find.byType(TaskListBody),
    matching: find.byWidgetPredicate(
      (w) => w is TaskCheckBox && w.title == title,
    ),
  );
  Finder faded(Finder check) =>
      find.descendant(of: check, matching: find.byType(Opacity));
  Map<String, Object?> server(AppTestBed bed, String id) =>
      bed.harness.remote.serverTaskById(id)!;

  Future<void> tapBox(WidgetTester tester, Finder f) async {
    await tester.tap(f);
    await tester.pump();
    await settle(tester, rounds: 12);
  }

  void expectUntouched(AppTestBed bed, String id) {
    expect(server(bed, id)['status'], 'open');
    expect(server(bed, id)['version'], 1);
    expect(bed.harness.remote.rpcCalls, isEmpty);
  }

  testWidgets(
    '§5.5 A21 받은편지함·오늘·내일·다음 7일·태그·폴더·일반 목록·하위 줄의 반복 체크 상자는 흐리고, 누르면 안내만 나온다',
    (tester) async {
      final bed = await openApp(
        tester,
        seed: (bed) {
          final remote = bed.harness.remote;
          remote.tables['list_groups']!.add(
            tableRow(
              'list_groups',
              'g1',
              changedAt: stamp,
              extra: {'name': '폴더', 'sort_order': 1.0},
            ),
          );
          remote.addList({
            ...serverList(id: 'l1', changedAt: stamp, name: '일'),
            'group_id': 'g1',
            'is_inbox': false,
          });
          remote.tables['tags']!.add(
            tableRow(
              'tags',
              'tg',
              changedAt: stamp,
              extra: {'name': '태그', 'color': null, 'sort_order': 1.0},
            ),
          );
          remote.tables['user_settings']!.add(
            settingsRow({'tomorrow': 'show', 'week': 'show', 'all': 'show'}),
          );
          remote
            ..addTask({
              ...taskIn('r', SyncHarness.inboxId, title: 'R', sortOrder: 1),
              ...repeating,
            })
            ..addTask({
              ...taskIn(
                'rc',
                SyncHarness.inboxId,
                title: 'R 하위',
                parentId: 'r',
                sortOrder: 2,
              ),
              ...repeating,
            })
            ..addTask({
              ...taskIn('n', SyncHarness.inboxId, title: 'N', sortOrder: 3),
            })
            ..addTask({
              ...taskIn('m', SyncHarness.inboxId, title: '내일 것', sortOrder: 4),
              ...repeating,
              'start_local': '2026-11-11T00:00:00',
            })
            ..addTask({
              ...taskIn('w', 'l1', title: '목록 것', tags: ['태그']),
              ...repeating,
            });
        },
      );

      Future<void> check(String view, String title) async {
        expect(box(title), findsOneWidget, reason: '$view: $title');
        expect(faded(box(title)), findsOneWidget, reason: '$view: 흐림');
        expect(
          tester.widget<TaskCheckBox>(box(title)).enabled,
          isTrue,
          reason: '$view: 누를 수 있는 상태',
        );
        await tapBox(tester, box(title));
        expect(find.text(blocked), findsOneWidget, reason: '$view: 안내');
        expect(find.text('작업이 완료되었습니다.'), findsNothing);
        await tester.pump(const Duration(seconds: 3));
        await settle(tester);
        expect(find.text(blocked), findsNothing, reason: '짧은 안내');
      }

      Future<void> open(String line) async {
        await tester.tap(
          find.descendant(
            of: find.byType(MenuPanel),
            matching: find.text(line),
          ),
        );
        await settle(tester);
      }

      await check('받은편지함', 'R');
      await check('받은편지함 하위', 'R 하위');
      expect(faded(box('N')), findsNothing);
      await open('오늘');
      await check('오늘', 'R');
      await open('내일');
      await check('내일', '내일 것');
      await open('다음 7일');
      await check('다음 7일', 'R');
      await open('태그');
      await check('태그', '목록 것');
      await open('폴더');
      await check('폴더', '목록 것');
      await open('일');
      await check('일반 목록', '목록 것');

      for (final id in ['r', 'rc', 'm', 'w']) {
        expectUntouched(bed, id);
      }
      expect(bed.harness.remote.tables['tasks'], hasLength(5), reason: '새 행 0');
      await closeApp(tester, bed);
    },
  );

  testWidgets('§5.5 A21 상세의 반복 체크 상자는 흐리고, 누르면 안내만 나온다', (tester) async {
    final bed = await openApp(
      tester,
      size: const Size(500, 900),
      seed: (bed) => bed.harness.remote.addTask({
        ...taskIn('r', SyncHarness.inboxId, title: 'R'),
        ...repeating,
      }),
    );
    await openRow(tester, 'R');
    final check = find.ancestor(
      of: semantics('상세 완료'),
      matching: find.byType(TaskCheckBox),
    );
    expect(check, findsOneWidget);
    expect(faded(check), findsOneWidget);
    await tapBox(tester, check);
    expect(find.text(blocked), findsOneWidget);
    expectUntouched(bed, 'r');
    await tester.pump(const Duration(seconds: 3));
    await closeApp(tester, bed);
  });

  testWidgets('§5.5 A21 상세를 연 반복 할 일이 완료 상태면 상자가 흐리지 않고 해제된다', (tester) async {
    final bed = await openApp(
      tester,
      size: const Size(500, 900),
      seed: (bed) => bed.harness.remote.addTask({
        ...taskIn('r', SyncHarness.inboxId, title: 'R'),
        ...repeating,
      }),
    );
    await openRow(tester, 'R');
    // 다른 기기가 완료한 것(완료한 뒤 반복을 켠 것과 같은 모양)을 당겨온다.
    bed.harness.clock.advance(const Duration(seconds: 1));
    server(bed, 'r')
      ..['status'] = 'completed'
      ..['completed_at'] = bed.harness.remote.nowText
      ..['version'] = 2
      ..['changed_at'] = bed.harness.remote.nowText;
    await tester.runAsync(bed.harness.engine.pull);
    await settle(tester, rounds: 12);
    final check = find.ancestor(
      of: semantics('상세 완료 해제'),
      matching: find.byType(TaskCheckBox),
    );
    expect(check, findsOneWidget);
    expect(faded(check), findsNothing);
    await tapBox(tester, check);
    expect(server(bed, 'r')['status'], 'open');
    expect(find.text(blocked), findsNothing);
    await closeApp(tester, bed);
  });

  testWidgets('§5.5 A21 완료 칸의 반복 할 일 체크 해제는 그대로 된다', (tester) async {
    final bed = await openApp(
      tester,
      seed: (bed) => bed.harness.remote.addTask({
        ...taskIn('r', SyncHarness.inboxId, title: 'R', status: 'completed'),
        ...repeating,
        'completed_at': stamp,
      }),
    );
    final done = find.byWidgetPredicate(
      (w) => w is TaskCheckBox && w.title == 'R' && w.completedRow,
    );
    expect(faded(done), findsNothing);
    await tapBox(tester, done);
    expect(server(bed, 'r')['status'], 'open');
    expect(find.text(blocked), findsNothing);
    await closeApp(tester, bed);
  });

  testWidgets('§5.5 A41 반복 할 일의 마지막 체크 항목을 체크하면 항목은 저장되고 할 일은 열린 채 안내가 뜬다', (
    tester,
  ) async {
    final bed = await openApp(
      tester,
      size: const Size(500, 900),
      seed: (bed) {
        seedChecklistTask(bed, 'c', '장', ['우유', '빵']);
        bed.harness.remote.serverTaskById('c')!.addAll(repeating);
      },
    );
    await openRow(tester, '장');
    await tester.tap(semantics('우유 체크').first);
    await settle(tester, rounds: 12);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
    expect(find.text(blocked), findsNothing, reason: '마지막 항목이 아니다');
    await tester.tap(semantics('빵 체크').first);
    await settle(tester, rounds: 12);
    expect(find.text(blocked), findsOneWidget);
    final items = bed.harness.remote.tables['checklist_items']!;
    expect(items.map((i) => i['is_checked']), everyElement(isTrue));
    expect(server(bed, 'c')['status'], 'open');
    await tester.pump(const Duration(seconds: 3));
    await closeApp(tester, bed);
  });

  testWidgets('§5.5 A40 반복이 아닌 부모를 완료하면 반복 하위(와 그 아래)는 열린 줄로 남는다', (
    tester,
  ) async {
    final bed = await openApp(
      tester,
      seed: (bed) {
        final remote = bed.harness.remote;
        remote
          ..addTask(taskIn('p', SyncHarness.inboxId, title: 'P', sortOrder: 1))
          ..addTask({
            ...taskIn(
              'r',
              SyncHarness.inboxId,
              title: '반복 하위',
              parentId: 'p',
              sortOrder: 2,
            ),
            ...repeating,
          })
          ..addTask(
            taskIn(
              'g',
              SyncHarness.inboxId,
              title: '반복 손자',
              parentId: 'r',
              sortOrder: 3,
            ),
          )
          ..addTask(
            taskIn(
              'n',
              SyncHarness.inboxId,
              title: '보통 하위',
              parentId: 'p',
              sortOrder: 4,
            ),
          );
      },
    );
    await tester.tap(box('P'));
    await tester.pump();
    await tester.runAsync(() => pumpEventQueue());
    await tester.pump();
    // 「완료 중」으로 잡히는 것은 부모와 보통 하위뿐이다.
    expect(tester.widget<TaskCheckBox>(box('보통 하위')).checked, isTrue);
    expect(tester.widget<TaskCheckBox>(box('반복 하위')).checked, isFalse);
    expect(tester.widget<TaskCheckBox>(box('반복 손자')).checked, isFalse);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester, rounds: 12);
    await tester.pump(const Duration(seconds: 4));
    await settle(tester, rounds: 12);

    expect(server(bed, 'p')['status'], 'completed');
    expect(server(bed, 'n')['status'], 'completed');
    for (final id in ['r', 'g']) {
      expect(server(bed, id)['status'], 'open', reason: id);
      expect(server(bed, id)['version'], 1, reason: id);
    }
    final call = bed.harness.remote.rpcCalls.single;
    expect(call.args['p_completed_child_ids'], ['n']);
    expect(box('반복 하위'), findsOneWidget);
    expect(box('반복 손자'), findsOneWidget);
    await closeApp(tester, bed);
  });
}
