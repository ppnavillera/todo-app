import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/menu_steps.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 슬라이드 메뉴의 줄 순서·개수·강조·구분선 (spec §5.11.12, 4A-1 계약 A23·A23b·A24, ITEM-120·121).
void main() {
  group('§5.11.12 메뉴 줄 [확인]', () {
    testWidgets('§5.11.12 보이기 값이 없는 계정: 위에서부터 전체·오늘·내일·다음 7일 → 기본함 → 태그 → 목록, 완료됨·포기함·휴지통 줄은 없다', (tester) async {
      final semantics = tester.ensureSemantics();
      final bed = await openMenuApp(tester, seed: (bed) {
        bed.harness.remote.tables['lists']!.add(listRow('l-personal', 'Personal', sortOrder: 1));
      });

      expect(lineOrder(tester, ['전체', '오늘', '내일', '다음 7일', '기본함', '태그', 'Personal']), ['전체', '오늘', '내일', '다음 7일', '기본함', '태그', 'Personal']);
      for (final name in ['완료됨', '포기함', '휴지통']) {
        expect(hasLine(name), isFalse, reason: '$name 줄은 4A-1 에 없다');
      }
      semantics.dispose();
      await closeApp(tester, bed);
    });

    testWidgets('§5.11.12 새 계정 기본(전체·내일·다음 7일 숨기기): 오늘 → 기본함 → 태그만 위쪽에 나온다', (tester) async {
      final bed = await openMenuApp(tester, seed: (bed) {
        bed.harness.remote.tables['user_settings']!.add(settingsRow({'all': 'hide', 'tomorrow': 'hide', 'week': 'hide'}));
      });

      expect(lineOrder(tester, ['전체', '오늘', '내일', '다음 7일', '기본함', '태그']), ['오늘', '기본함', '태그']);
      await closeApp(tester, bed);
    });

    testWidgets('§5.11.12 줄 개수: 오늘 2·기본함 3·Personal 2·Work 2 — 완료·삭제는 빼고 하위 할 일·노트는 센다', (tester) async {
      final bed = await openMenuApp(tester, seed: (bed) {
        final remote = bed.harness.remote;
        remote.tables['lists']!
          ..add(listRow('l-personal', 'Personal', sortOrder: 1))
          ..add(listRow('l-work', 'Work', sortOrder: 2));
        remote
          ..addTask(taskIn('i1', SyncHarness.inboxId, title: 'Workout', start: '2026-11-10T09:00'))
          ..addTask(taskIn('i2', SyncHarness.inboxId, title: 'Return book'))
          ..addTask(taskIn('i3', SyncHarness.inboxId, title: 'Groceries', start: '2026-11-10T10:00'))
          ..addTask(taskIn('i4', SyncHarness.inboxId, title: '끝낸 것', status: 'completed'))
          ..addTask(taskIn('p1', 'l-personal', title: '노트', kind: 'note'))
          ..addTask(taskIn('p2', 'l-personal', title: '하위', parentId: 'p1'))
          ..addTask(taskIn('w1', 'l-work', title: 'Work 1'))
          ..addTask(taskIn('w2', 'l-work', title: 'Work 2'))
          ..addTask({...taskIn('w3', 'l-work', title: '지운 것'), 'deleted_at': '2026-11-10T09:00:00.000000+00:00'});
      });

      expect(countOf(tester, '오늘'), '2');
      expect(countOf(tester, '기본함'), '3');
      expect(countOf(tester, 'Personal'), '2');
      expect(countOf(tester, 'Work'), '2');
      await closeApp(tester, bed);
    });

    testWidgets('§5.11.12 줄을 누르면 화면 제목과 그 줄의 할 일만 나오고(다른 목록 할 일은 없음) 그 줄이 강조된다', (tester) async {
      final semantics = tester.ensureSemantics();
      final bed = await openMenuApp(tester, seed: (bed) {
        bed.harness.remote.tables['lists']!.add(listRow('l-work', 'Work', sortOrder: 1));
        bed.harness.remote
          ..addTask(taskIn('i1', SyncHarness.inboxId, title: '기본함 할 일'))
          ..addTask(taskIn('w1', 'l-work', title: '일 할 일'));
      });
      expect(find.text('기본함 할 일'), findsOneWidget);
      expect(find.text('일 할 일'), findsNothing);
      expect(isSelectedLine(tester, '기본함'), isTrue);

      await tester.tap(menuLine('Work'));
      await settle(tester);

      expect(find.text('일 할 일'), findsOneWidget);
      expect(find.text('기본함 할 일'), findsNothing);
      expect(find.text('Work'), findsNWidgets(2), reason: '메뉴 줄과 화면 제목');
      expect(isSelectedLine(tester, 'Work'), isTrue);
      expect(isSelectedLine(tester, '기본함'), isFalse);
      semantics.dispose();
      await closeApp(tester, bed);
    });
  });

  group('§5.11.12 목록 구분선 [확인]', () {
    Future<AppTestBed> openWithLists(WidgetTester tester, int plain, {int inFolder = 0}) => openMenuApp(tester, seed: (bed) {
      final remote = bed.harness.remote;
      if (inFolder > 0) {
        remote.tables['list_groups']!.add(tableRow('list_groups', 'g1', changedAt: '2026-11-10T08:00:05.000000+00:00', extra: {'name': '폴더', 'sort_order': 9.0}));
      }
      for (var i = 0; i < plain; i++) {
        remote.tables['lists']!.add(listRow('l$i', 'L$i', sortOrder: i + 1));
      }
      for (var i = 0; i < inFolder; i++) {
        remote.tables['lists']!.add(listRow('f$i', 'F$i', groupId: 'g1', sortOrder: i + 1));
      }
    });

    testWidgets('§5.11.12 일반 목록 4개면 구분선이 없고 폴더 안에 하나 더 만들어 5개가 되면 있다', (tester) async {
      final four = await openWithLists(tester, 4);
      expect(find.byType(Divider), findsNothing);
      await closeApp(tester, four);

      // 폴더 자신은 일반 목록이 아니라서 세지 않는다 (평가 1회차 A24): 일반 목록 3개 + 폴더 안 1개 = 4개 → 없음.
      final fourWithFolder = await openWithLists(tester, 3, inFolder: 1);
      expect(find.byType(Divider), findsNothing);
      await closeApp(tester, fourWithFolder);

      final five = await openWithLists(tester, 4, inFolder: 1);
      expect(find.byType(Divider), findsOneWidget);
      await closeApp(tester, five);
    });
  });
}
