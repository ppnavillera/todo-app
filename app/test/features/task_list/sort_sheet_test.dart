import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app_theme.dart';
import 'package:todo_app/features/task_list/list_body.dart';
import 'package:todo_app/features/task_list/task_row.dart';

import '../../support/app_harness.dart';
import '../../support/menu_steps.dart';
import '../../support/sync_harness.dart';

/// ⋮ 「목록 옵션」과 「그룹 및 정렬」 창 (spec §5.11.9, 4A-2 계약 단계 3·A40·A40b, 캡처 `09-sort-menu`·`09b-sort-panel`).
/// 접근성 값 「오름차순」·「내림차순」은 이 파일(위젯 테스트)로 판정한다 (계약 A40 비고). 위젯 테스트 시계는 2026-11-10.
void main() {
  Finder body() => find.byType(TaskListBody);

  /// 화면 본문 안의 할 일 제목들을 위에서 아래로.
  List<String> titles(WidgetTester tester) {
    final found = <(double, String)>[
      for (final t in tester.widgetList<TaskRowTile>(
        find.descendant(of: body(), matching: find.byType(TaskRowTile)),
      ))
        (tester.getTopLeft(find.byWidget(t)).dy, t.row.task?.title ?? ''),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    return [for (final e in found) e.$2];
  }

  void seed(AppTestBed bed) {
    bed.harness.remote
      ..addTask({
        ...taskIn('t1', SyncHarness.inboxId, title: '낮음 일', sortOrder: 1),
        'priority': 1,
      })
      ..addTask({
        ...taskIn('t2', SyncHarness.inboxId, title: '높음 일', sortOrder: 2),
        'priority': 5,
      })
      ..addTask({
        ...taskIn('t3', SyncHarness.inboxId, title: '없음 일', sortOrder: 3),
        'priority': 0,
      })
      ..addTask({
        ...taskIn('t4', SyncHarness.inboxId, title: '중간 일', sortOrder: 4),
        'priority': 3,
      });
  }

  Future<AppTestBed> openApp(
    WidgetTester tester, {
    Size size = const Size(411, 900),
  }) => openMenuApp(tester, size: size, seed: seed);

  Future<void> openOptions(WidgetTester tester) async {
    await tester.tap(find.bySemanticsLabel('목록 옵션'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400)); // 메뉴가 다 열릴 때까지
  }

  Future<void> openPanel(WidgetTester tester) async {
    await openOptions(tester);
    await tester.tap(find.text('그룹 및 정렬'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400)); // 창이 다 열릴 때까지
  }

  Future<void> tapChip(WidgetTester tester, String label) async {
    await tester.tap(find.bySemanticsLabel(label));
    await settle(tester);
  }

  /// 칩의 접근성 노드.
  SemanticsNode chip(WidgetTester tester, String label) =>
      tester.getSemantics(find.bySemanticsLabel(label));

  Future<Map<String, Object?>> inboxRow(
    WidgetTester tester,
    AppTestBed bed,
  ) async => (await tester.runAsync(
    () => bed.harness.store.getRow('lists', SyncHarness.inboxId),
  ))!;

  group('§5.11.9 ⋮ 「목록 옵션」 (캡처 09-sort-menu)', () {
    testWidgets(
      '§5.11.9 A92 항목은 「완료된 할일 숨기기」·「그룹 및 정렬」·「선택」뿐이다 (뷰·배경·자세히 보기 등은 만들지 않는다)',
      (tester) async {
        final bed = await openApp(tester);
        await openOptions(tester);

        expect(find.byType(PopupMenuItem<Object?>), findsNothing);
        expect(find.text('그룹 및 정렬'), findsOneWidget);
        expect(find.text('완료된 할일 숨기기'), findsOneWidget);
        expect(find.text('선택'), findsOneWidget);
        for (final other in [
          '뷰',
          '배경',
          '자세히 보기',
          '옵션 보기',
          '열 관리',
          '공유',
        ]) {
          expect(find.text(other), findsNothing, reason: other);
        }
        await closeApp(tester, bed);
      },
    );

    testWidgets(
      '§5.11.9 Q87 「완료된 할일 숨기기」를 누르면 user_settings.data.showCompleted 가 false 가 되고 다음에는 「완료된 할일 보이기」다',
      (tester) async {
        final bed = await openMenuApp(
          tester,
          size: const Size(411, 900),
          seed: (bed) {
            seed(bed);
            bed.harness.remote.tables['user_settings']!.add(
              settingsRow({'week': 'show'}),
            );
          },
        );
        await openOptions(tester);
        await tester.tap(find.text('완료된 할일 숨기기'));
        await settle(tester);

        final row = await tester.runAsync(
          () => bed.harness.store.getRow('user_settings', 's1'),
        );
        expect((row!['data']! as Map)['showCompleted'], false);
        expect((row['data']! as Map)['smartListVisibility'], {'week': 'show'});
        await openOptions(tester);
        expect(find.text('완료된 할일 보이기'), findsOneWidget);
        expect(find.text('완료된 할일 숨기기'), findsNothing);
        await closeApp(tester, bed);
      },
    );
  });

  group('§5.11.9 「그룹 및 정렬」 창 (캡처 09b-sort-panel)', () {
    for (final wide in [false, true]) {
      testWidgets(
        '§5.11.9 ${wide ? '폭 900(가운데 창)' : '폭 411(아래 창)'}: 일반 목록은 그룹 6·정렬 7칩, 캡처 글자 그대로, 「관리 ›」 없음',
        (tester) async {
          final bed = await openApp(
            tester,
            size: wide ? const Size(900, 1200) : const Size(411, 900),
          );
          await openPanel(tester);

          expect(find.text('그룹화하기'), findsOneWidget);
          expect(find.text('정렬'), findsOneWidget);
          expect(find.textContaining('관리'), findsNothing);
          for (final name in ['사용자 설정', '날짜', '작성 날짜', '태그', '우선 순위', '없음']) {
            expect(
              find.bySemanticsLabel('그룹 $name'),
              findsOneWidget,
              reason: '그룹 $name',
            );
          }
          for (final name in [
            '사용자 설정',
            '날짜',
            '작성 날짜',
            '수정된 날짜',
            '제목',
            '태그',
            '우선 순위',
          ]) {
            expect(
              find.bySemanticsLabel('정렬 $name'),
              findsOneWidget,
              reason: '정렬 $name',
            );
          }
          expect(find.bySemanticsLabel(RegExp('^그룹 (?!및)')), findsNWidgets(6));
          expect(find.bySemanticsLabel(RegExp('^정렬 ')), findsNWidgets(7));
          await closeApp(tester, bed);
        },
      );
    }

    testWidgets(
      '§5.11.9 K2 (b) 새 기본함의 강조: 정렬 「사용자 설정」, 그룹 「없음」 (저장 기본이 none)',
      (tester) async {
        final bed = await openApp(tester);
        await openPanel(tester);

        expect(
          chip(tester, '정렬 사용자 설정').flagsCollection.isSelected,
          Tristate.isTrue,
        );
        expect(
          chip(tester, '그룹 없음').flagsCollection.isSelected,
          Tristate.isTrue,
        );
        expect(
          chip(tester, '그룹 사용자 설정').flagsCollection.isSelected,
          isNot(Tristate.isTrue),
        );
        await closeApp(tester, bed);
      },
    );
  });

  group('§5.11.9 A40 K3 정렬 칩 (우선 순위·날짜·제목만 다시 누르면 방향이 바뀐다)', () {
    testWidgets(
      '§5.11.9 A40 정렬 「우선 순위」: 높은 것이 위, lists.sort_by=priority·sort_dir=desc 저장, 다른 목록은 그대로, 서버에도 간다',
      (tester) async {
        final bed = await openMenuApp(
          tester,
          size: const Size(411, 900),
          seed: (bed) {
            seed(bed);
            bed.harness.remote.tables['lists']!.add(listRow('l-work', 'Work'));
          },
        );
        expect(titles(tester), [
          '낮음 일',
          '높음 일',
          '없음 일',
          '중간 일',
        ], reason: '사용자 지정 순서');
        await openPanel(tester);
        await tapChip(tester, '정렬 우선 순위');

        final row = await inboxRow(tester, bed);
        expect(
          [row['sort_by'], row['sort_dir'], row['group_by']],
          ['priority', 'desc', 'none'],
        );
        final work = await tester.runAsync(
          () => bed.harness.store.getRow('lists', 'l-work'),
        );
        expect(work!['sort_by'], isNot('priority'), reason: '다른 목록은 그대로');
        expect(
          chip(tester, '정렬 우선 순위').flagsCollection.isSelected,
          Tristate.isTrue,
        );
        await tester.tapAt(const Offset(200, 60));
        await settle(tester);
        expect(titles(tester), ['높음 일', '중간 일', '낮음 일', '없음 일']);
        await settle(tester, rounds: 12);
        final serverInbox = bed.harness.remote.tables['lists']!.firstWhere(
          (r) => r['id'] == SyncHarness.inboxId,
        );
        expect(
          [serverInbox['sort_by'], serverInbox['sort_dir']],
          ['priority', 'desc'],
        );
        await closeApp(tester, bed);
      },
    );

    testWidgets(
      '§5.11.9 A40 고른 「우선 순위」를 다시 누르면 오름으로 뒤집히고(sort_dir 저장) ↑ 표시와 접근성 값 「오름차순」, 또 누르면 「내림차순」·↓',
      (tester) async {
        final bed = await openApp(tester);
        await openPanel(tester);
        await tapChip(tester, '정렬 우선 순위');
        expect(chip(tester, '정렬 우선 순위').value, '내림차순');
        expect(find.byKey(const Key('dir-desc')), findsOneWidget);

        await tapChip(tester, '정렬 우선 순위');
        expect(chip(tester, '정렬 우선 순위').value, '오름차순');
        expect(find.byKey(const Key('dir-asc')), findsOneWidget);
        expect((await inboxRow(tester, bed))['sort_dir'], 'asc');

        await tapChip(tester, '정렬 우선 순위');
        expect(chip(tester, '정렬 우선 순위').value, '내림차순');
        expect((await inboxRow(tester, bed))['sort_dir'], 'desc');
        await closeApp(tester, bed);
      },
    );

    testWidgets('§5.11.9 A40 날짜·제목도 다시 누르면 뒤집힌다 (기본은 오름)', (tester) async {
      final bed = await openApp(tester);
      await openPanel(tester);
      for (final name in ['날짜', '제목']) {
        await tapChip(tester, '정렬 $name');
        expect(chip(tester, '정렬 $name').value, '오름차순', reason: '$name 기본');
        expect((await inboxRow(tester, bed))['sort_dir'], 'asc');
        await tapChip(tester, '정렬 $name');
        expect(chip(tester, '정렬 $name').value, '내림차순', reason: '$name 뒤집힘');
        expect((await inboxRow(tester, bed))['sort_dir'], 'desc');
      }
      await closeApp(tester, bed);
    });

    testWidgets(
      '§5.11.9 A40b 작성 날짜·수정된 날짜·태그·사용자 설정 칩은 다시 눌러도 sort_dir·표시가 안 바뀐다 (방향 글자 없음)',
      (tester) async {
        final bed = await openApp(tester);
        await openPanel(tester);
        for (final name in ['작성 날짜', '수정된 날짜', '태그', '사용자 설정']) {
          await tapChip(tester, '정렬 $name');
          await tapChip(tester, '정렬 $name');
          await tapChip(tester, '정렬 $name');
          final row = await inboxRow(tester, bed);
          expect(row['sort_dir'], 'asc', reason: name);
          expect(
            chip(tester, '정렬 $name').value,
            isEmpty,
            reason: '$name 접근성 값 없음',
          );
          expect(find.byKey(const Key('dir-asc')), findsNothing);
          expect(find.byKey(const Key('dir-desc')), findsNothing);
        }
        await closeApp(tester, bed);
      },
    );

    testWidgets(
      '§5.11.9 A40b 다른 칩으로 옮기면 그 칩의 기본 방향으로 저장된다 (우선 순위 내림 → 작성 날짜 오름)',
      (tester) async {
        final bed = await openApp(tester);
        await openPanel(tester);
        await tapChip(tester, '정렬 우선 순위');
        expect((await inboxRow(tester, bed))['sort_dir'], 'desc');
        await tapChip(tester, '정렬 작성 날짜');

        final row = await inboxRow(tester, bed);
        expect([row['sort_by'], row['sort_dir']], ['createdAt', 'asc']);
        expect(
          find.byKey(const Key('dir-desc')),
          findsNothing,
          reason: '방향 표시는 고른 방향 칩에만',
        );
        await closeApp(tester, bed);
      },
    );
  });

  group('§5.11.9 A40 그룹 칩', () {
    testWidgets(
      '§5.11.9 A40 그룹 「우선 순위」: group_by=priority 저장, 높음·중간·낮음·없음 머리글, 그룹 칩에는 방향이 없다',
      (tester) async {
        final bed = await openApp(tester);
        await openPanel(tester);
        await tapChip(tester, '그룹 우선 순위');
        await tapChip(tester, '그룹 우선 순위');

        final row = await inboxRow(tester, bed);
        expect(
          [row['group_by'], row['sort_dir']],
          ['priority', 'asc'],
          reason: '정렬 방향은 그대로',
        );
        expect(chip(tester, '그룹 우선 순위').value, isEmpty);
        await tester.tapAt(const Offset(200, 60));
        await settle(tester);
        expect(
          [
            for (final t in tester.widgetList<SectionHeaderTile>(
              find.byType(SectionHeaderTile),
            ))
              t.text,
          ],
          ['높음', '중간', '낮음', '없음'],
        );
        await closeApp(tester, bed);
      },
    );

    testWidgets(
      '§5.11.9 K2 (b) 그룹 「사용자 설정」은 머리글 없이 「없음」과 같이 그리고 저장값만 custom 이다',
      (tester) async {
        final bed = await openApp(tester);
        await openPanel(tester);
        await tapChip(tester, '그룹 우선 순위');
        await tapChip(tester, '그룹 사용자 설정');

        expect((await inboxRow(tester, bed))['group_by'], 'custom');
        expect(
          chip(tester, '그룹 사용자 설정').flagsCollection.isSelected,
          Tristate.isTrue,
        );
        expect(
          chip(tester, '그룹 없음').flagsCollection.isSelected,
          isNot(Tristate.isTrue),
        );
        await tester.tapAt(const Offset(200, 60));
        await settle(tester);
        expect(find.byType(SectionHeaderTile), findsNothing);
        await closeApp(tester, bed);
      },
    );
  });

  group('§5.11.9 K1 K3 특수 보기(오늘)의 선택지와 저장', () {
    testWidgets(
      '§5.11.9 A40 오늘: 선택지에 진행률·완료 시각·사용자 설정이 없고 정렬은 우선순위·태그·사전순·날짜, 그룹은 없음·우선순위·태그·날짜·목록',
      (tester) async {
        final bed = await openApp(tester, size: const Size(900, 1200));
        await tester.tap(menuLine('오늘'));
        await settle(tester);
        await openPanel(tester);

        expect(find.bySemanticsLabel(RegExp('^그룹 (?!및)')), findsNWidgets(5));
        expect(find.bySemanticsLabel(RegExp('^정렬 ')), findsNWidgets(4));
        expect(find.bySemanticsLabel('정렬 사용자 설정'), findsNothing);
        expect(find.bySemanticsLabel('그룹 사용자 설정'), findsNothing);
        for (final name in ['진행률', '완료 시각']) {
          expect(find.textContaining(name), findsNothing);
        }
        await closeApp(tester, bed);
      },
    );

    testWidgets(
      '§5.11.9 A40b 오늘의 칩 이름은 §5.11.9 말 그대로다: 그룹 없음·우선순위·태그·날짜·목록, 정렬 우선순위·태그·사전순·날짜',
      (tester) async {
        final bed = await openApp(tester, size: const Size(900, 1200));
        await tester.tap(menuLine('오늘'));
        await settle(tester);
        await openPanel(tester);

        for (final name in ['없음', '우선순위', '태그', '날짜', '목록']) {
          expect(
            find.bySemanticsLabel('그룹 $name'),
            findsOneWidget,
            reason: '그룹 $name',
          );
        }
        for (final name in ['우선순위', '태그', '사전순', '날짜']) {
          expect(
            find.bySemanticsLabel('정렬 $name'),
            findsOneWidget,
            reason: '정렬 $name',
          );
        }
        expect(find.bySemanticsLabel('정렬 우선 순위'), findsNothing);
        expect(find.bySemanticsLabel('정렬 제목'), findsNothing);
        await closeApp(tester, bed);
      },
    );

    testWidgets(
      '§5.11.9 K1 A40 오늘에서 고른 값은 lists 가 아니라 user_settings.data.listView.views[smart:today] 에 저장되고 서버에도 간다',
      (tester) async {
        final bed = await openMenuApp(
          tester,
          size: const Size(900, 1200),
          seed: (bed) {
            seed(bed);
            bed.harness.remote.tables['user_settings']!.add(
              settingsRow({'week': 'show'}),
            );
          },
        );
        await tester.tap(menuLine('오늘'));
        await settle(tester);
        await openPanel(tester);
        await tapChip(tester, '정렬 사전순');
        await tapChip(tester, '정렬 사전순');
        await tapChip(tester, '그룹 우선순위');

        final settings = await tester.runAsync(
          () => bed.harness.store.getRow('user_settings', 's1'),
        );
        final views =
            ((settings!['data']! as Map)['listView']! as Map)['views']! as Map;
        expect(views['smart:today'], {
          'groupBy': 'priority',
          'sortBy': 'title',
          'sortDir': 'desc',
        });
        expect((settings['data']! as Map)['smartListVisibility'], {
          'week': 'show',
        });
        final inbox = await inboxRow(tester, bed);
        expect(
          inbox['sort_by'],
          isNot('title'),
          reason: '오늘의 설정이 기본함 열에 새지 않는다',
        );
        await settle(tester, rounds: 12);
        final server = bed.harness.remote.tables['user_settings']!.firstWhere(
          (r) => r['id'] == 's1',
        );
        expect(
          (((server['data']! as Map)['listView']! as Map)['views']!
              as Map)['smart:today'],
          isNotNull,
        );
        await closeApp(tester, bed);
      },
    );

    testWidgets('§5.11.9 K3 오늘에서는 「태그」가 고정이고 「우선순위」·「날짜」·「사전순」이 방향 칩이다', (
      tester,
    ) async {
      final bed = await openApp(tester, size: const Size(900, 1200));
      await tester.tap(menuLine('오늘'));
      await settle(tester);
      await openPanel(tester);

      await tapChip(tester, '정렬 태그');
      await tapChip(tester, '정렬 태그');
      expect(chip(tester, '정렬 태그').value, isEmpty);
      await tapChip(tester, '정렬 날짜');
      await tapChip(tester, '정렬 날짜');
      expect(chip(tester, '정렬 날짜').value, '내림차순');
      await closeApp(tester, bed);
    });
  });

  group('§5.11.9 A40c 칩 「날짜」는 화면에 보이는 행 날짜(날 단위)로 정렬한다', () {
    void seedDates(AppTestBed bed) {
      Map<String, Object?> dated(
        String id,
        String title,
        String? start,
        String? due, {
        required bool allDay,
        required double order,
      }) => {
        ...taskIn(
          id,
          SyncHarness.inboxId,
          title: title,
          sortOrder: order,
          start: start,
        ),
        'due_local': due,
        'is_all_day': allDay,
      };
      bed.harness.remote
        ..addTask(
          dated(
            'x-ga',
            '가',
            '2026-11-11T00:00:00',
            null,
            allDay: true,
            order: 3,
          ),
        )
        ..addTask(
          dated(
            'x-na',
            '나',
            '2026-11-10T00:00:00',
            '2026-11-13T00:00:00',
            allDay: true,
            order: 4,
          ),
        )
        ..addTask(
          dated(
            'x-da',
            '다',
            '2026-11-10T10:00:00',
            '2026-11-10T11:00:00',
            allDay: false,
            order: 2,
          ),
        )
        ..addTask(
          dated(
            'x-ma',
            '마',
            '2026-11-10T15:00:00',
            '2026-11-10T16:00:00',
            allDay: false,
            order: 1,
          ),
        )
        ..addTask(dated('x-ra', '라', null, null, allDay: false, order: 0));
    }

    testWidgets(
      '§5.11.9 A40c 오름차순: 마→다(같은 날은 사용자 지정 순서)→가(내일)→나(마지막 날 11월 12일), 날짜 없음(라) 맨 뒤. 내림차순: 나→가→마→다→라',
      (tester) async {
        final bed = await openMenuApp(
          tester,
          size: const Size(411, 900),
          seed: seedDates,
        );
        await openPanel(tester);
        await tapChip(tester, '정렬 날짜');
        await tester.tapAt(const Offset(200, 60));
        await settle(tester);
        expect(titles(tester), ['마', '다', '가', '나', '라']);
        expect(
          [
            for (final t in tester.widgetList<TaskRowTile>(
              find.byType(TaskRowTile),
            ))
              t.row.dateLabel,
          ],
          containsAll(['오후 4:00', '오전 11:00', '내일', '11월 12일']),
        ); // 차2: 오늘의 시각 있는 할 일은 시각

        await openPanel(tester);
        await tapChip(tester, '정렬 날짜');
        await tester.tapAt(const Offset(200, 60));
        await settle(tester);
        expect(titles(tester), ['나', '가', '마', '다', '라']);
        await closeApp(tester, bed);
      },
    );
  });

  group('§5.11.9 창이 닫혀도 고른 값이 남는다 (새로고침 뒤에도)', () {
    testWidgets('§5.11.9 A40 창을 닫고 다시 열면 고른 칩이 강조돼 있다', (tester) async {
      final bed = await openApp(tester);
      await openPanel(tester);
      await tapChip(tester, '정렬 제목');
      await tester.tapAt(const Offset(200, 60));
      await settle(tester);
      await openPanel(tester);

      expect(chip(tester, '정렬 제목').flagsCollection.isSelected, Tristate.isTrue);
      expect(
        chip(tester, '정렬 사용자 설정').flagsCollection.isSelected,
        isNot(Tristate.isTrue),
      );
      await closeApp(tester, bed);
    });
  });
  for (final size in [const Size(411, 900), const Size(1000, 900)]) {
    testWidgets(
      '§5.11.9 A40 ${size.width.toInt()}폭: 「그룹 및 정렬」 창 뒤의 가림막은 원본 캡처 09b 의 약 20% 검정이다 (기본 54% 가 아니다)',
      (tester) async {
        final bed = await openApp(tester, size: size);
        await openPanel(tester);
        final barriers = tester
            .widgetList<ModalBarrier>(find.byType(ModalBarrier))
            .where((b) => b.color != null && b.color!.a > 0)
            .toList();
        expect(barriers.last.color, sortPanelScrimColor);
        await closeApp(tester, bed);
      },
    );
  }
}
