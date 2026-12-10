import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';

/// 정렬·그룹 칩 누르기와 저장 자리, 끌기 가능 조건, 끌어 놓은 뒤 값 (spec §5.11.9·§4.10, 4A-2 계약 단계 3·K1·K2 (b)·K3·K4, A40·A40b·A41).
void main() {
  final today = DateTime.utc(2026, 11, 10);
  const inboxRow = MenuListRow(id: 'inbox', name: '', isInbox: true);
  const listRow = MenuListRow(id: 'w', name: 'Work');
  MenuInputs inputs({
    List<MenuListRow> lists = const [inboxRow, listRow],
    List<MenuTagRow> tags = const [MenuTagRow(id: 't1', name: 'home')],
    Map<String, Map<String, String>> views = const {},
    List<MenuTaskRow> tasks = const [],
    Map<String, Map<String, double>> sortOrders = const {},
  }) => MenuInputs(lists: lists, tags: tags, viewSettings: views, tasks: tasks, sortOrders: sortOrders, today: today);

  ListViewSettings settings(SortKey sort, {bool? desc, SortKey group = SortKey.none}) => ListViewSettings(
    group: group == SortKey.customOrder ? SortKey.none : group,
    chipGroup: group,
    sort: sort,
    descending: desc ?? defaultDescending(sort),
  );

  group('§5.11.9 K3 정렬 칩 누르기: 방향이 있는 칩(우선 순위·날짜·제목)만 다시 누르면 뒤집힌다', () {
    test('§5.11.9 K3 우선 순위(기본 내림)를 다시 누르면 오름, 또 누르면 내림', () {
      final a = settingsAfterSortChip(settings(SortKey.priority), SortKey.priority);
      expect([a.sort, a.descending], [SortKey.priority, false]);
      final b = settingsAfterSortChip(a, SortKey.priority);
      expect([b.sort, b.descending], [SortKey.priority, true]);
    });

    test('§5.11.9 K3 날짜·제목(기본 오름)을 다시 누르면 내림', () {
      for (final key in [SortKey.dueDate, SortKey.title]) {
        final next = settingsAfterSortChip(settings(key), key);
        expect([next.sort, next.descending], [key, true], reason: key.name);
      }
    });

    test('§5.11.9 A40b K3 작성 날짜·수정된 날짜·태그·사용자 설정 칩은 다시 눌러도 기본 방향으로 고정이다', () {
      for (final key in [SortKey.createdAt, SortKey.modifiedAt, SortKey.tag, SortKey.customOrder]) {
        final once = settingsAfterSortChip(settings(key), key);
        final twice = settingsAfterSortChip(once, key);
        expect(once, settings(key), reason: key.name);
        expect(twice, settings(key), reason: key.name);
      }
    });

    test('§5.11.9 A40b K3 다른 칩으로 옮기면 그 칩의 기본 방향이다 (우선 순위 내림 → 작성 날짜 오름, 날짜 내림 → 우선 순위 내림)', () {
      final created = settingsAfterSortChip(settings(SortKey.priority), SortKey.createdAt);
      expect([created.sort, created.descending], [SortKey.createdAt, false]);
      final priority = settingsAfterSortChip(settings(SortKey.dueDate, desc: true), SortKey.priority);
      expect([priority.sort, priority.descending], [SortKey.priority, true]);
    });

    test('§5.11.9 K3 정렬 칩을 눌러도 그룹은 그대로다', () {
      final next = settingsAfterSortChip(settings(SortKey.priority, group: SortKey.customOrder), SortKey.title);
      expect(next.chipGroup, SortKey.customOrder);
    });
  });

  group('§5.11.9 K2 (b)·K3 그룹 칩', () {
    test('§5.11.9 K2 (b) 「사용자 설정」은 그리기만 「없음」과 같고 저장값은 custom 으로 구분된다', () {
      final next = settingsAfterGroupChip(settings(SortKey.priority), SortKey.customOrder);
      expect(next.group, SortKey.none);
      expect(next.chipGroup, SortKey.customOrder);
      final write = viewSettingsWriteOf(MenuTarget.inbox, inputs(), next)!;
      expect(write.groupBy, 'custom');
      final none = viewSettingsWriteOf(MenuTarget.inbox, inputs(), settingsAfterGroupChip(next, SortKey.none))!;
      expect(none.groupBy, 'none');
    });

    test('§5.11.9 K3 그룹 칩에는 방향이 없다: 정렬·방향은 그대로, 같은 그룹 칩을 다시 눌러도 같다', () {
      final base = settings(SortKey.dueDate, desc: true, group: SortKey.priority);
      final again = settingsAfterGroupChip(base, SortKey.priority);
      expect(again, base);
      final other = settingsAfterGroupChip(base, SortKey.tag);
      expect([other.sort, other.descending], [SortKey.dueDate, true]);
    });
  });

  group('§5.11.9 K1 N4 저장 자리와 문자열', () {
    test('§5.11.9 K1 기본함·일반 목록은 lists 행에 쓴다 (기본함은 기본함 행의 ID)', () {
      final next = settings(SortKey.priority, group: SortKey.dueDate);
      final inbox = viewSettingsWriteOf(MenuTarget.inbox, inputs(), next)!;
      expect([inbox.listId, inbox.viewKey, inbox.groupBy, inbox.sortBy, inbox.sortDir], ['inbox', null, 'dueDate', 'priority', 'desc']);
      final list = viewSettingsWriteOf(MenuTarget.list('w'), inputs(), next)!;
      expect(list.listId, 'w');
    });

    test('§5.11.9 K1 특수·태그·폴더 보기는 user_settings 보기 키에 쓴다 (태그는 이름이 아니라 ID)', () {
      final next = settings(SortKey.title);
      expect(viewSettingsWriteOf(MenuTarget.smart(SpecialList.today), inputs(), next)!.viewKey, 'smart:today');
      expect(viewSettingsWriteOf(MenuTarget.smart(SpecialList.week), inputs(), next)!.viewKey, 'smart:week');
      expect(viewSettingsWriteOf(MenuTarget.tag('home'), inputs(), next)!.viewKey, 'tag:t1');
      expect(viewSettingsWriteOf(MenuTarget.group('g1'), inputs(), next)!.viewKey, 'group:g1');
    });

    test('§5.11.9 K1 저장할 곳을 못 찾으면(없는 태그·없는 목록) null', () {
      expect(viewSettingsWriteOf(MenuTarget.tag('none'), inputs(), settings(SortKey.title)), isNull);
      expect(viewSettingsWriteOf(MenuTarget.list('zz'), inputs(), settings(SortKey.title)), isNull);
    });

    test('§5.11.9 N4 저장한 값을 다시 읽으면 같은 설정이다 (lists 열 왕복·보기 키 왕복, 「사용자 설정」 그룹 포함)', () {
      final next = settings(SortKey.priority, desc: false, group: SortKey.customOrder);
      final write = viewSettingsWriteOf(MenuTarget.list('w'), inputs(), next)!;
      final back = viewSettingsOf(
        MenuTarget.list('w'),
        inputs(lists: [inboxRow, MenuListRow(id: 'w', name: 'Work', groupBy: write.groupBy, sortBy: write.sortBy, sortDir: write.sortDir)]),
      );
      expect(back, next);
      final viewWrite = viewSettingsWriteOf(MenuTarget.smart(SpecialList.today), inputs(), next)!;
      final viewBack = viewSettingsOf(
        MenuTarget.smart(SpecialList.today),
        inputs(views: {'smart:today': {'groupBy': viewWrite.groupBy, 'sortBy': viewWrite.sortBy, 'sortDir': viewWrite.sortDir}}),
      );
      expect(viewBack.sort, SortKey.priority);
      expect(viewBack.descending, false);
    });

    test('§5.11.9 K2 (b) 새 목록의 저장 기본 그룹은 none 이라 「없음」 칩이 강조된다 (「사용자 설정」은 custom 을 골랐을 때만)', () {
      final fresh = viewSettingsOf(MenuTarget.list('w'), inputs());
      expect(fresh.chipGroup, SortKey.none);
      final custom = viewSettingsOf(MenuTarget.list('w'), inputs(lists: [inboxRow, const MenuListRow(id: 'w', name: 'W', groupBy: 'custom')]));
      expect(custom.chipGroup, SortKey.customOrder);
      expect(custom.group, SortKey.none);
    });

    test('§5.11.9 K2 (c) 저장값이 없는 특수 보기는 기본값이다 (오늘 그룹 없음·우선순위, 다음 7일 그룹 날짜)', () {
      expect(viewSettingsOf(MenuTarget.smart(SpecialList.today), inputs()).chipGroup, SortKey.none);
      expect(viewSettingsOf(MenuTarget.smart(SpecialList.week), inputs()).chipGroup, SortKey.dueDate);
      expect(viewSettingsOf(MenuTarget.tag('home'), inputs()).chipGroup, SortKey.list);
    });
  });

  group('§5.11.9 보기 종류별 선택지', () {
    test('§5.11.9 일반 목록(기본함 포함)은 list, 오늘·전체·내일·다음 7일은 special, 태그·폴더는 tagOrFolder', () {
      expect(sortViewKindOf(MenuTarget.inbox), SortViewKind.list);
      expect(sortViewKindOf(MenuTarget.list('w')), SortViewKind.list);
      expect(sortViewKindOf(MenuTarget.smart(SpecialList.today)), SortViewKind.special);
      expect(sortViewKindOf(MenuTarget.tag('home')), SortViewKind.tagOrFolder);
      expect(sortViewKindOf(MenuTarget.group('g1')), SortViewKind.tagOrFolder);
    });
  });

  group('§4.10 A41 K4 끌어 순서 바꾸기', () {
    test('§4.10 A41 정렬 = 사용자 설정이고 그룹 = 없음·사용자 설정인 기본함·일반 목록에서만 끌 수 있다', () {
      expect(dragAllowedIn(MenuTarget.inbox, settings(SortKey.customOrder)), isTrue);
      expect(dragAllowedIn(MenuTarget.list('w'), settings(SortKey.customOrder, group: SortKey.customOrder)), isTrue);
      expect(dragAllowedIn(MenuTarget.list('w'), settings(SortKey.customOrder, group: SortKey.priority)), isFalse, reason: '그룹이 있다');
      expect(dragAllowedIn(MenuTarget.list('w'), settings(SortKey.priority)), isFalse, reason: '정렬이 사용자 설정이 아니다');
      expect(dragAllowedIn(MenuTarget.smart(SpecialList.today), settings(SortKey.customOrder)), isFalse, reason: '특수 목록');
      expect(dragAllowedIn(MenuTarget.tag('home'), settings(SortKey.customOrder)), isFalse);
      expect(dragAllowedIn(MenuTarget.group('g1'), settings(SortKey.customOrder)), isFalse);
    });

    test('§4.10 A41 끌어 놓은 값을 저장할 목록: 기본함은 기본함 행의 ID, 일반 목록은 그 ID, 그 밖의 보기는 없다', () {
      expect(dragListIdOf(MenuTarget.inbox, inputs()), 'inbox');
      expect(dragListIdOf(MenuTarget.list('w'), inputs()), 'w');
      expect(dragListIdOf(MenuTarget.smart(SpecialList.today), inputs()), isNull);
    });

    ViewRow row(String id, int depth) => ViewRow(key: 'task:$id@', depth: depth);

    test('§4.10 A41 같은 단계 줄끼리 묶고 하위 줄은 부모 아래에 붙는다 (하위 할 일이 맨 위 줄과 섞이지 않는다)', () {
      final blocks = viewBlocksOf([row('a', 0), row('a1', 1), row('a1x', 2), row('a2', 1), row('b', 0), row('c', 0), row('c1', 1)]);
      expect([for (final b in blocks) b.row.key], ['task:a@', 'task:b@', 'task:c@']);
      expect([for (final b in blocks[0].children) b.row.key], ['task:a1@', 'task:a2@']);
      expect(blocks[0].children[0].children.single.row.key, 'task:a1x@');
      expect(blocks[1].children, isEmpty);
      expect(blocks[2].children.single.row.key, 'task:c1@');
    });

    MenuTaskRow task(String id, double order) => MenuTaskRow(id: id, listId: 'inbox', sortOrder: order);

    test('§4.10 A41 끌어 놓은 뒤 저장은 보이는 줄 전부의 값이다: 바뀐 줄은 이웃 사이 값, 나머지는 현재 값 그대로 (sort_orders 값이 tasks.sort_order 를 이긴다)', () {
      final input = inputs(
        tasks: [task('a', 10), task('b', 20), task('c', 30)],
        sortOrders: {'list:inbox': {'c': 5}}, // c 는 override 로 가장 앞: 현재 순서 c(5) a(10) b(20)
      );
      // c 를 b 뒤로: 새 순서 a b c → c 의 이웃은 b(20) 뒤라 20 + 1.
      final values = sortOrdersAfterDrop(
        input: input,
        siblingIdsInNewOrder: ['a', 'b', 'c'],
        movedId: 'c',
        visibleIds: ['a', 'b', 'c'],
      );
      expect(values, {'a': 10.0, 'b': 20.0, 'c': 21.0});
    });

    test('§4.10 A41 같은 단계 밖의 보이는 줄(하위 할 일)도 현재 값으로 함께 저장한다', () {
      final input = inputs(tasks: [task('a', 1), task('a1', 5), task('b', 2), task('c', 3)]);
      final values = sortOrdersAfterDrop(
        input: input,
        siblingIdsInNewOrder: ['c', 'a', 'b'],
        movedId: 'c',
        visibleIds: ['a', 'a1', 'b', 'c'],
      );
      expect(values.keys.toSet(), {'a', 'a1', 'b', 'c'});
      expect(values['a1'], 5.0);
      expect(values['c'], 0.0, reason: '맨 위로 끌면 가장 앞 줄 값 − 1');
    });

    test('§4.10 A41 값이 같은 줄들(기본 0 이 여럿)이면 위에서 아래로 1, 2, 3 … 으로 다시 매긴다', () {
      final input = inputs(tasks: [task('a', 0), task('b', 0), task('c', 0)]);
      final values = sortOrdersAfterDrop(input: input, siblingIdsInNewOrder: ['c', 'a', 'b'], movedId: 'c', visibleIds: ['a', 'b', 'c']);
      expect(values, {'c': 1.0, 'a': 2.0, 'b': 3.0});
    });

    test('§4.10 Q97 끌어 놓은 뒤 새 할 일은 합친 값의 최솟값보다 작아 맨 위다 (sort_orders 값 포함)', () {
      final input = inputs(tasks: [task('a', 10), task('b', 20)], sortOrders: {'list:inbox': {'b': 3}});
      final existing = [for (final t in input.tasks) taskOrderOf(t, input)];
      expect(newTaskOrderAtTop(existing), 2, reason: 'b 의 override 3 이 최솟값 → 3 − 1');
    });
  });
}
