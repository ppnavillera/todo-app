import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app_theme.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/features/task_list/list_body.dart';
import 'package:todo_app/features/task_list/task_row.dart';

import '../../support/app_harness.dart';
import '../../support/menu_steps.dart';
import '../../support/quick_add_steps.dart';
import '../../support/sync_harness.dart';

/// 목록 화면 행·묶음 머리글·접기 (spec §4.5·§5.11.2·§5.11.9, 4A-2 계약 단계 2·A35~A39·A42, 5장 날짜 데이터 표).
/// 위젯 테스트의 시계는 2026-11-10(화)이다 → D = 11월 10일. 계약 표의 「12월 9일」 같은 글자는 이 달력으로 옮긴 값이다.
void main() {
  /// 날짜 데이터 한 건: [startDay]·[dueDay] 는 D 로부터의 날 수 (마감은 배타적 종일 기간이면 마지막 날 다음 날 0시).
  JsonRow dated(
    String id, {
    required int startDay,
    int startHour = 0,
    int? dueDay,
    int dueHour = 0,
    bool allDay = true,
    int priority = 0,
    List<String> tags = const [],
    String listId = SyncHarness.inboxId,
    String? parentId,
    bool collapsed = false,
    String content = '',
    String kind = 'text',
    double sortOrder = 0,
  }) {
    String text(int offset, int hour) => DateTime.utc(
      2026,
      11,
      10 + offset,
      hour,
    ).toIso8601String().replaceFirst('.000Z', '');
    return {
      ...taskIn(
        id,
        listId,
        title: id,
        sortOrder: sortOrder,
        kind: kind,
        parentId: parentId,
        tags: tags,
      ),
      'start_local': text(startDay, startHour),
      'due_local': dueDay == null ? null : text(dueDay, dueHour),
      'is_all_day': allDay,
      'priority': priority,
      'is_collapsed': collapsed,
      'content': content,
    };
  }

  /// 계약 5장 날짜 데이터 d1~d11.
  void seedDates(AppTestBed bed) {
    bed.harness.remote
      ..addTask(dated('d1', startDay: -1))
      ..addTask(dated('d2', startDay: 0, priority: 5))
      ..addTask(dated('d3', startDay: 1))
      ..addTask(
        dated(
          'd4',
          startDay: 1,
          startHour: 10,
          dueDay: 1,
          dueHour: 11,
          allDay: false,
          tags: ['home'],
        ),
      )
      ..addTask(dated('d5', startDay: 0, dueDay: 3, priority: 3))
      ..addTask(
        dated(
          'd6',
          startDay: 0,
          startHour: 10,
          dueDay: 2,
          dueHour: 10,
          allDay: false,
          priority: 1,
        ),
      )
      ..addTask(dated('d7', startDay: -2, dueDay: 2))
      ..addTask(dated('d8', startDay: -3, dueDay: -1))
      ..addTask(dated('d9', startDay: 6, collapsed: true))
      ..addTask(
        taskIn('d9-child', SyncHarness.inboxId, title: 'd9 하위', parentId: 'd9'),
      )
      ..addTask(dated('d10', startDay: 8))
      ..addTask(dated('d11', startDay: 5, dueDay: 10));
    bed.harness.remote.tables['user_settings']!.add(
      settingsRow({'tomorrow': 'show', 'week': 'show', 'all': 'show'}),
    );
  }

  Finder body() => find.byType(TaskListBody);
  Finder inBody(Finder f) => find.descendant(of: body(), matching: f);

  Future<void> open(WidgetTester tester, String line) async {
    await tester.tap(menuLine(line));
    await settle(tester);
  }

  bool onScreen(String title) => inBody(find.text(title)).evaluate().isNotEmpty;

  group('§5.11.2 오늘·내일 목록의 행 글자 (A36·A37, 5장 날짜 데이터 d1~d11)', () {
    testWidgets(
      '§5.11.2 A36 오늘 목록에 d1·d2·d5·d6·d7·d8 이 있고 d3·d4·d9·d10·d11 은 없다, 행 오른쪽 글자는 표의 「오늘 목록」 열',
      (tester) async {
        final bed = await openMenuApp(
          tester,
          size: const Size(900, 1600),
          seed: seedDates,
        );
        await open(tester, '오늘');

        for (final title in ['d1', 'd2', 'd5', 'd6', 'd7', 'd8']) {
          expect(onScreen(title), isTrue, reason: title);
        }
        for (final title in ['d3', 'd4', 'd9', 'd10', 'd11']) {
          expect(onScreen(title), isFalse, reason: title);
        }
        expect(
          inBody(find.text('11월 9일')),
          findsOneWidget,
          reason: 'd1 (표의 12월 9일)',
        );
        expect(inBody(find.text('오늘')), findsOneWidget, reason: 'd2');
        expect(
          inBody(find.text('11월 12일')),
          findsNWidgets(2),
          reason: 'd5·d6 (표의 12월 12일)',
        );
        expect(inBody(find.text('내일')), findsOneWidget, reason: 'd7');
        expect(
          inBody(find.text('11월 8일')),
          findsOneWidget,
          reason: 'd8 (표의 12월 8일)',
        );
        await closeApp(tester, bed);
      },
    );

    testWidgets('§5.11.2 A37 H-a 내일 목록에는 d3·d4·d5·d6·d7 만 있고 다섯 행이 모두 「내일」이다', (
      tester,
    ) async {
      final bed = await openMenuApp(
        tester,
        size: const Size(900, 1600),
        seed: seedDates,
      );
      await open(tester, '내일');

      for (final title in ['d3', 'd4', 'd5', 'd6', 'd7']) {
        expect(onScreen(title), isTrue, reason: title);
      }
      for (final title in ['d1', 'd2', 'd8', 'd9', 'd10', 'd11']) {
        expect(onScreen(title), isFalse, reason: title);
      }
      expect(inBody(find.text('내일')), findsNWidgets(5));
      expect(inBody(find.text('11월 12일')), findsNothing);
      await closeApp(tester, bed);
    });
  });

  group('§5.11.2 다음 7일 묶음 머리글 (A39, H-d, N2)', () {
    testWidgets(
      '§5.11.2 A39 다음 7일 머리글이 위에서 아래로 기한 초과 2·화, 오늘 4·수, 내일 2·일, 11월 15일 1·월, 11월 16일 2 이고 창 밖 날짜 머리글은 없다',
      (tester) async {
        final bed = await openMenuApp(
          tester,
          size: const Size(900, 1600),
          seed: seedDates,
        );
        await open(tester, '다음 7일');

        final tiles = find.byType(SectionHeaderTile);
        final got = [
          for (final tile in tester.widgetList<SectionHeaderTile>(tiles))
            (tile.text, tile.count),
        ];
        expect(got, [
          ('기한 초과', 2),
          ('화, 오늘', 4),
          ('수, 내일', 2),
          ('일, 11월 15일', 1),
          ('월, 11월 16일', 2),
        ]);
        expect(
          inBody(
            find.textContaining('11월 19일'),
          ).evaluate().where((e) => (e.widget as Text).data!.contains(',')),
          isEmpty,
          reason: '창 밖 날짜 머리글 없음',
        );
        expect(onScreen('d10'), isFalse);
        expect(
          onScreen('d9 하위'),
          isFalse,
          reason: '날짜 없는 하위 할 일은 독립 행이 아니고 접힌 부모의 개수에만 센다',
        );
        // N2 (사람 결정 2026-12-11): 날짜 머리글 아래 행 글자는 그 머리글의 날짜와 같다. 「오늘」 머리글 아래 d2·d5·d6·d7 모두 「오늘」,
        // 「내일」 머리글 아래 d3·d4 「내일」, d11 은 머리글 11월 15일 아래 행 글자 11월 15일 (자기 날짜 11월 19일은 보이지 않는다).
        expect(inBody(find.text('오늘')), findsNWidgets(4));
        expect(inBody(find.text('내일')), findsNWidgets(2));
        expect(inBody(find.text('11월 12일')), findsNothing);
        expect(inBody(find.text('11월 19일')), findsNothing);
        expect(inBody(find.text('11월 15일')), findsOneWidget);
        // 「기한 초과」 줄만 자기 날짜: d1 11월 9일, d8 11월 8일.
        expect(inBody(find.text('11월 9일')), findsOneWidget);
        expect(inBody(find.text('11월 8일')), findsOneWidget);
        // 4A-2 검수 1회차: 「오늘」·「내일」만 앱 파랑, 그 밖의 날짜(지난 날짜 포함)는 보조 글자색.
        Color? colorOf(String text) =>
            tester.widget<Text>(inBody(find.text(text)).first).style?.color;
        expect(colorOf('오늘'), appPrimaryColor);
        expect(colorOf('내일'), appPrimaryColor);
        expect(colorOf('11월 15일'), const Color(rowDateOtherColor));
        expect(colorOf('11월 9일'), const Color(rowDateOtherColor));
        expect(colorOf('11월 16일'), const Color(rowDateOtherColor));
        await closeApp(tester, bed);
      },
    );

    testWidgets('§5.11.2 A39 머리글 ∨ 를 누르면 그 묶음이 접히고 다시 누르면 펼쳐진다 (A42)', (
      tester,
    ) async {
      final bed = await openMenuApp(
        tester,
        size: const Size(900, 1600),
        seed: seedDates,
      );
      await open(tester, '다음 7일');
      expect(onScreen('d1'), isTrue);

      await tester.tap(find.bySemanticsLabel('기한 초과 접기'));
      await settle(tester);
      expect(onScreen('d1'), isFalse);
      expect(onScreen('d8'), isFalse);
      expect(onScreen('d2'), isTrue, reason: '다른 묶음은 그대로');

      await tester.tap(find.bySemanticsLabel('기한 초과 펼치기'));
      await settle(tester);
      expect(onScreen('d1'), isTrue);
      await closeApp(tester, bed);
    });
  });

  group('§4.5 행 모양 (03-inbox·04-today, Q83 9)', () {
    Finder checkboxWith(Color color) => find.byWidgetPredicate((w) {
      if (w is! Container) {
        return false;
      }
      final d = w.decoration;
      return d is BoxDecoration &&
          d.border is Border &&
          (d.border! as Border).top.color == color;
    });

    testWidgets(
      '§4.5 체크 상자 색은 우선순위 값 5 빨강·3 노랑·1 파랑·0 회색을 따른다 (priorityColors)',
      (tester) async {
        final bed = await openMenuApp(
          tester,
          seed: (bed) {
            bed.harness.remote
              ..addTask(dated('p5', startDay: 0, priority: 5))
              ..addTask(dated('p3', startDay: 0, priority: 3))
              ..addTask(dated('p1', startDay: 0, priority: 1))
              ..addTask(dated('p0', startDay: 0));
          },
        );
        for (final entry in priorityColors.entries) {
          expect(
            checkboxWith(Color(entry.value)),
            findsOneWidget,
            reason: '값 ${entry.key}',
          );
        }
        await closeApp(tester, bed);
      },
    );

    testWidgets('§4.5 Q83 9 행에는 태그 글자가 없다 (태그 home 이 붙은 할 일의 행에 「home」이 없다)', (
      tester,
    ) async {
      final bed = await openMenuApp(
        tester,
        seed: (bed) {
          bed.harness.remote.addTask(dated('d4', startDay: 0, tags: ['home']));
        },
      );
      expect(onScreen('d4'), isTrue);
      expect(inBody(find.text('home')), findsNothing);
      expect(inBody(find.textContaining('home')), findsNothing);
      await closeApp(tester, bed);
    });

    testWidgets(
      '§4.5 노트는 체크 상자가 없다, 본문이 있으면 본문 아이콘이 있다, 하위 할 일이 있으면 접기 표시가 있다',
      (tester) async {
        final bed = await openMenuApp(
          tester,
          seed: (bed) {
            bed.harness.remote
              ..addTask(dated('note1', startDay: 0, kind: 'note'))
              ..addTask(dated('body1', startDay: 0, content: 'milk, eggs'))
              ..addTask(dated('parent', startDay: 0))
              ..addTask(
                taskIn(
                  'child',
                  SyncHarness.inboxId,
                  title: '자식',
                  parentId: 'parent',
                ),
              );
          },
        );
        expect(
          inBody(find.byIcon(Icons.sticky_note_2_outlined)),
          findsOneWidget,
        );
        expect(
          checkboxWith(priorityColorOf(0)),
          findsNWidgets(3),
          reason: '노트 하나를 뺀 body1·parent·자식',
        );
        expect(inBody(find.byIcon(Icons.article_outlined)), findsOneWidget);
        expect(find.bySemanticsLabel('parent 접기'), findsOneWidget);
        expect(find.bySemanticsLabel('자식 접기'), findsNothing);
        await closeApp(tester, bed);
      },
    );

    testWidgets(
      '§4.5 특수 목록·태그·폴더 보기에서는 행 왼쪽에 소속 목록 색 띠가 있고 일반 목록 화면에는 없다 (04-today)',
      (tester) async {
        final bed = await openMenuApp(
          tester,
          seed: (bed) {
            bed.harness.remote.tables['lists']!.add({
              ...listRow('l-work', 'Work', sortOrder: 1),
              'color': listColorChoices['빨강'],
            });
            bed.harness.remote
              ..addTask(dated('w1', startDay: 0, listId: 'l-work'))
              ..addTask(dated('i1', startDay: 0));
          },
        );
        Finder strip() => find.byWidgetPredicate(
          (w) =>
              w is ColoredBox &&
              w.color == parseListColor(listColorChoices['빨강']),
        );
        await open(tester, '오늘');
        expect(
          inBody(strip()),
          findsOneWidget,
          reason: 'Work 의 행만 (기본함은 색이 없다)',
        );
        await open(tester, 'Work');
        expect(inBody(strip()), findsNothing, reason: '일반 목록 화면에는 띠가 없다');
        await closeApp(tester, bed);
      },
    );
  });

  group('§4.5 하위 할 일 접기 (A42, ITEM-138)', () {
    testWidgets(
      '§4.5 A42 접기 표시를 누르면 하위 줄이 숨고 tasks.is_collapsed 만 바뀐다 (updated_at 은 그대로), 다시 누르면 펼쳐진다',
      (tester) async {
        final bed = await openMenuApp(
          tester,
          seed: (bed) {
            bed.harness.remote
              ..addTask(dated('parent', startDay: 0))
              ..addTask(
                taskIn(
                  'child',
                  SyncHarness.inboxId,
                  title: '자식',
                  parentId: 'parent',
                ),
              );
          },
        );
        expect(onScreen('자식'), isTrue);
        final before = await tester.runAsync(
          () => bed.harness.store.getRow('tasks', 'parent'),
        );

        await tester.tap(find.bySemanticsLabel('parent 접기'));
        await settle(tester);
        expect(onScreen('자식'), isFalse);
        expect(find.bySemanticsLabel('parent 펼치기'), findsOneWidget);
        final after = await tester.runAsync(
          () => bed.harness.store.getRow('tasks', 'parent'),
        );
        expect(after!['is_collapsed'], isTrue);
        expect(
          after['updated_at'],
          before!['updated_at'],
          reason: '접힘만 바꾸면 updated_at 을 건드리지 않는다',
        );
        final call = bed.harness.remote.updateCalls.singleWhere(
          (c) => c.id == 'parent',
        );
        expect(call.changes, {'is_collapsed': true});

        await tester.tap(find.bySemanticsLabel('parent 펼치기'));
        await settle(tester);
        expect(onScreen('자식'), isTrue);
        await closeApp(tester, bed);
      },
    );
  });

  group('§5.11.9 새 할 일은 목록 맨 위 (A35, Q83 4, D-20)', () {
    testWidgets(
      '§5.11.9 A35 빠른 추가한 할 일이 기본함 맨 위에 보이고 sort_order 는 보이는 줄의 가장 작은 값보다 작다',
      (tester) async {
        final bed = await openMenuApp(
          tester,
          seed: (bed) {
            bed.harness.remote
              ..addTask(dated('a', startDay: 0, sortOrder: 1))
              ..addTask(dated('b', startDay: 0, sortOrder: 2));
          },
        );
        await openQuickAdd(tester);
        await typeAndSend(tester, '새 일');
        await tester.pump(const Duration(milliseconds: 400));
        await settle(tester);

        final titles = [
          for (final t in tester.widgetList<Text>(inBody(find.byType(Text))))
            t.data,
        ];
        expect(titles.indexOf('새 일'), lessThan(titles.indexOf('a')));
        final row = bed.harness.remote.insertedPayloads.singleWhere(
          (p) => p['title'] == '새 일',
        );
        expect(row['sort_order'], 0, reason: '가장 작은 값 1 − 1');
        await closeApp(tester, bed);
      },
    );

    testWidgets(
      '§5.11.9 A35 빈 목록에 처음 넣으면 sort_order 는 0 이고, 두 번째 새 할 일이 그 위에 온다',
      (tester) async {
        final bed = await openMenuApp(tester);
        await openQuickAdd(tester);
        await typeAndSend(tester, '첫째');
        await tester.pump(const Duration(milliseconds: 400));
        await typeAndSend(tester, '둘째');
        await tester.pump(const Duration(milliseconds: 400));
        await settle(tester);

        final titles = [
          for (final t in tester.widgetList<Text>(inBody(find.byType(Text))))
            t.data,
        ];
        expect(titles.indexOf('둘째'), lessThan(titles.indexOf('첫째')));
        expect(
          bed.harness.remote.insertedPayloads
              .map((p) => p['sort_order'])
              .toList(),
          [0, -1],
        );
        await closeApp(tester, bed);
      },
    );
  });
}
