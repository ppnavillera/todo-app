import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/menu_steps.dart';
import '../../support/rows.dart';

/// 메뉴 항목 고정 (spec §5.11.12, 4A-1 계약 A22·A25, ITEM-119·122): 길게 누르기·오른쪽 클릭 메뉴, 「고정됨」·「고정 취소」, 저장된 순서, 없는 항목은 뺌.
void main() {
  Future<void> pin(WidgetTester tester, String line, {bool rightClick = false}) async {
    if (rightClick) {
      await tester.tap(menuLine(line), buttons: kSecondaryMouseButton);
    } else {
      await tester.longPress(menuLine(line));
    }
    await settle(tester);
    await tester.pump(const Duration(seconds: 1)); // 팝업 메뉴가 다 펼쳐질 때까지
    await tester.tap(find.text('고정'));
    await settle(tester);
  }

  List<Object?> sentItems(AppTestBed bed) => [for (final c in bed.harness.remote.rpcCalls.where((c) => c.name == 'put_pins')) c.args['p_items']];

  group('§5.11.12 고정 [확인]', () {
    testWidgets('§5.11.12 오늘을 길게 눌러 「고정」하면 「고정됨」 안내가 뜨고 고정 영역(맨 위)으로 올라가며 R13 이 저장된다', (tester) async {
      final bed = await openMenuApp(tester);

      await pin(tester, '오늘');

      expect(find.text('고정됨'), findsOneWidget);
      expect(lineOrder(tester, ['오늘', '전체']), ['오늘', '전체'], reason: '고정 영역은 전체보다 위');
      expect(find.text('오늘'), findsNWidgets(1), reason: '고정하면 원래 자리에는 나오지 않는다 (같은 줄이 둘 생기지 않는다)');
      expect(sentItems(bed), [
        [
          {'type': 'smartList', 'id': 'today'},
        ],
      ]);
      await tester.pump(const Duration(seconds: 3));
      await closeApp(tester, bed);
    });

    testWidgets('§5.11.12 PC: 오른쪽 클릭도 같은 메뉴를 연다 (고정 → 고정 취소), 두 번째 고정은 저장된 순서 뒤에 붙는다', (tester) async {
      final bed = await openMenuApp(tester);

      await pin(tester, '기본함', rightClick: true);
      await pin(tester, '내일', rightClick: true);

      expect(lineOrder(tester, ['기본함', '내일', '전체', '오늘']).take(2), ['기본함', '내일']);
      expect(sentItems(bed).last, [
        {'type': 'list', 'id': 'list-inbox'},
        {'type': 'smartList', 'id': 'tomorrow'},
      ]);

      await tester.longPress(menuLine('기본함'));
      await settle(tester);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('고정 취소'), findsOneWidget, reason: '이미 고정된 줄의 메뉴는 「고정 취소」');
      await tester.tap(find.text('고정 취소'));
      await settle(tester);

      expect(sentItems(bed).last, [
        {'type': 'smartList', 'id': 'tomorrow'},
      ]);
      expect(lineOrder(tester, ['내일', '전체', '오늘', '기본함']), ['내일', '전체', '오늘', '기본함']);
      await tester.pump(const Duration(seconds: 3));
      await closeApp(tester, bed);
    });

    testWidgets('§5.11.12 이미 고정한 줄을 「고정 취소」로 풀면 메뉴가 닫힌 뒤 「고정 취소」 안내가 뜨고 잠시 뒤 사라진다 (고정은 「고정됨」)', (tester) async {
      final bed = await openMenuApp(tester);
      await pin(tester, '오늘');
      expect(find.text('고정됨'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('고정됨'), findsNothing, reason: '안내는 잠시 뒤 사라진다');

      await tester.longPress(menuLine('오늘'));
      await settle(tester);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('고정 취소'), findsOneWidget, reason: '팝업 메뉴 항목');
      await tester.tap(find.text('고정 취소'));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 600)); // 팝업 메뉴가 닫히는 움직임

      expect(find.text('고정 취소'), findsOneWidget, reason: '메뉴 항목은 사라지고 안내 하나만 남는다');
      expect(find.text('고정됨'), findsNothing);
      expect(sentItems(bed).last, isEmpty, reason: '모두 풀면 빈 목록이 저장된다');
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('고정 취소'), findsNothing);
      await closeApp(tester, bed);
    });

    testWidgets('§5.11.12 서버에 저장된 순서(position)대로 고정 영역이 나오고, 저장 목록에 없는 목록·태그를 가리키는 고정은 뺀다', (tester) async {
      final bed = await openMenuApp(tester, seed: (bed) {
        bed.harness.remote.tables['lists']!.add(listRow('l-work', 'Work', sortOrder: 1));
        bed.harness.remote.tables['pins']!
          ..add(tableRow('pins', 'p1', changedAt: '2026-11-10T08:00:11.000000+00:00', extra: {'position': 1, 'type': 'list', 'ref_id': 'l-work'}))
          ..add(tableRow('pins', 'p2', changedAt: '2026-11-10T08:00:12.000000+00:00', extra: {'position': 2, 'type': 'list', 'ref_id': 'l-gone'}))
          ..add(tableRow('pins', 'p3', changedAt: '2026-11-10T08:00:13.000000+00:00', extra: {'position': 3, 'type': 'tag', 'ref_id': 'ghost-tag'}))
          ..add(tableRow('pins', 'p4', changedAt: '2026-11-10T08:00:14.000000+00:00', extra: {'position': 4, 'type': 'smartList', 'ref_id': 'today'}));
      });

      expect(lineOrder(tester, ['Work', '오늘', '전체']).take(2), ['Work', '오늘']);
      expect(hasLine('ghost-tag'), isFalse);
      await closeApp(tester, bed);
    });

    testWidgets('§5.11.12 고정한 목록을 서버에서 지우면(묘비) 메뉴에서 그 고정 줄이 빠진다', (tester) async {
      final bed = await openMenuApp(tester, seed: (bed) {
        bed.harness.remote.tables['lists']!.add(listRow('l-work', 'Work', sortOrder: 1));
        bed.harness.remote.tables['pins']!.add(tableRow('pins', 'p1', changedAt: '2026-11-10T08:00:11.000000+00:00', extra: {'position': 1, 'type': 'list', 'ref_id': 'l-work'}));
      });
      expect(lineOrder(tester, ['Work', '전체']), ['Work', '전체']);

      await tester.runAsync(() async {
        bed.harness.remote.tables['lists']!.removeWhere((r) => r['id'] == 'l-work');
        bed.harness.remote.addDeletion(serverDeletion(id: 'd1', changedAt: '2026-11-10T09:30:00.000000+00:00', tableName: 'lists', rowId: 'l-work'));
        await bed.harness.engine.pull();
        await bed.harness.engine.idle();
      });
      await settle(tester);

      expect(hasLine('Work'), isFalse);
      await closeApp(tester, bed);
    });

    testWidgets('§5.11.12 목록·폴더·태그 줄도 고정된다 (R13 항목 유형 list·listGroup·tag)', (tester) async {
      final bed = await openMenuApp(tester, seed: (bed) {
        bed.harness.remote.tables['lists']!.add(listRow('l-work', 'Work', sortOrder: 1));
        bed.harness.remote.tables['list_groups']!.add(tableRow('list_groups', 'g1', changedAt: '2026-11-10T08:00:05.000000+00:00', extra: {'name': '폴더', 'sort_order': 5.0}));
        bed.harness.remote.tables['tags']!.add(tableRow('tags', 't1', changedAt: '2026-11-10T08:00:06.000000+00:00', extra: {'name': 'home'}));
      });
      await tester.tap(menuLine('태그'));
      await settle(tester);

      await pin(tester, 'Work');
      await pin(tester, '폴더');
      await pin(tester, 'home');

      expect(sentItems(bed).last, [
        {'type': 'list', 'id': 'l-work'},
        {'type': 'listGroup', 'id': 'g1'},
        {'type': 'tag', 'id': 'home'},
      ]);
      await tester.pump(const Duration(seconds: 3));
      await closeApp(tester, bed);
    });
  });
}
