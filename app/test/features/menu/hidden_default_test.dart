import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/menu_steps.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 숨김 설정인 전체·오늘·내일·다음 7일을 고정 항목으로 열면 기본 목록(기본함) 내용이 화면에 나온다 (spec §5.11.12, 4A-1 계약 A23c).
/// 예정·태그는 이 처리를 하지 않는다.
void main() {
  List<Map<String, Object?>> pinsOf(List<(String, String)> items) => [
    for (var i = 0; i < items.length; i++)
      tableRow('pins', 'p$i', changedAt: '2026-11-10T08:00:1$i.000000+00:00', extra: {'position': i + 1, 'type': items[i].$1, 'ref_id': items[i].$2}),
  ];

  void seedTasks(AppTestBed bed) {
    bed.harness.remote.tables['lists']!.add(listRow('l-work', 'Work', sortOrder: 1));
    bed.harness.remote
      ..addTask(taskIn('i1', SyncHarness.inboxId, title: '기본함 할 일'))
      ..addTask(taskIn('w1', 'l-work', title: '오늘 일정', start: '2026-11-10T09:00'));
  }

  group('§5.11.12 숨김 설정인 특수 목록 열기 [확인]', () {
    testWidgets('§5.11.12 숨기기인 오늘을 고정 항목으로 열면 제목은 그 줄 이름 그대로이고 내용은 기본함 할 일이다 (오늘 일정은 나오지 않는다)', (tester) async {
      final bed = await openMenuApp(tester, seed: (bed) {
        seedTasks(bed);
        bed.harness.remote.tables['user_settings']!.add(settingsRow({'today': 'hide'}));
        bed.harness.remote.tables['pins']!.addAll(pinsOf([('smartList', 'today')]));
      });
      expect(lineOrder(tester, ['오늘', '전체']).first, '오늘', reason: '고정 영역에는 숨김 설정이어도 줄이 있다');

      await tester.tap(menuLine('오늘'));
      await settle(tester);

      expect(find.text('기본함 할 일'), findsOneWidget);
      expect(find.text('오늘 일정'), findsNothing);
      expect(find.text('오늘'), findsNWidgets(2), reason: '메뉴의 고정 줄과 화면 제목');
      await closeApp(tester, bed);
    });

    testWidgets('§5.11.12 자동이고 비었으면 기본함 내용, 할 일이 생기면 그 목록의 내용이다', (tester) async {
      final empty = await openMenuApp(tester, seed: (bed) {
        bed.harness.remote.addTask(taskIn('i1', SyncHarness.inboxId, title: '기본함 할 일'));
        bed.harness.remote.tables['user_settings']!.add(settingsRow({'week': 'auto'}));
        bed.harness.remote.tables['pins']!.addAll(pinsOf([('smartList', 'week')]));
      });
      await tester.tap(menuLine('다음 7일'));
      await settle(tester);
      expect(find.text('기본함 할 일'), findsOneWidget, reason: '다음 7일이 비어 있다');
      await closeApp(tester, empty);

      final filled = await openMenuApp(tester, seed: (bed) {
        seedTasks(bed);
        bed.harness.remote.tables['user_settings']!.add(settingsRow({'week': 'auto'}));
        bed.harness.remote.tables['pins']!.addAll(pinsOf([('smartList', 'week')]));
      });
      await tester.tap(menuLine('다음 7일'));
      await settle(tester);
      expect(find.text('오늘 일정'), findsOneWidget);
      expect(find.text('기본함 할 일'), findsNothing);
      await closeApp(tester, filled);
    });

    testWidgets('§5.11.12 태그 목록이 숨기기여도 고정한 태그를 열면 그 태그의 할 일이 나온다 (기본 목록 내용으로 바뀌지 않는다)', (tester) async {
      final bed = await openMenuApp(tester, seed: (bed) {
        bed.harness.remote.tables['tags']!.add(tableRow('tags', 't1', changedAt: '2026-11-10T08:00:03.000000+00:00', extra: {'name': 'home'}));
        bed.harness.remote
          ..addTask(taskIn('i1', SyncHarness.inboxId, title: '기본함 할 일'))
          ..addTask(taskIn('h1', SyncHarness.inboxId, title: '집안일', tags: const ['home']));
        bed.harness.remote.tables['user_settings']!.add(settingsRow({'tags': 'hide'}));
        bed.harness.remote.tables['pins']!.addAll(pinsOf([('tag', 'home')]));
      });
      expect(hasLine('태그'), isFalse, reason: '태그 목록이 숨기기면 태그 줄이 없다');

      await tester.tap(menuLine('home'));
      await settle(tester);

      expect(find.text('집안일'), findsOneWidget);
      expect(find.text('기본함 할 일'), findsNothing);
      await closeApp(tester, bed);
    });
  });
}
