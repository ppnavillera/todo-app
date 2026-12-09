import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';

/// 메뉴 줄·개수·고정 (§5.11.12, 4A-1 계약 8장). 날짜는 벽시계 값(UTC 플래그)이다.
void main() {
  final today = DateTime.utc(2026, 12, 9);
  const smartNames = {
    SpecialList.all: '전체',
    SpecialList.today: '오늘',
    SpecialList.tomorrow: '내일',
    SpecialList.week: '다음 7일',
  };

  const inbox = MenuListRow(id: 'inbox', name: '받은편지함', isInbox: true);
  const personal = MenuListRow(id: 'personal', name: 'Personal', sortOrder: 1);
  const work = MenuListRow(id: 'work', name: 'Work', sortOrder: 2);

  MenuTaskRow task(
    String id,
    String listId, {
    int status = 0,
    String? parent,
    bool note = false,
    DateTime? deleted,
    List<String> tags = const [],
    DateTime? start,
  }) => MenuTaskRow(
    id: id,
    listId: listId,
    status: status,
    parentId: parent,
    isNote: note,
    deletedAt: deleted,
    tags: tags,
    start: start,
    sortOrder: id.codeUnitAt(0).toDouble(),
  );

  MenuTree build(MenuInputs input) =>
      buildMenu(input, smartNames: smartNames, inboxName: '기본함');
  Map<String, int> counts(MenuTree tree) => {
    for (final l in [
      ...tree.pinned,
      ...tree.smart,
      if (tree.inbox != null) tree.inbox!,
      ...tree.tags,
    ])
      l.name: l.count,
    for (final n in tree.lists) ...{
      n.line.name: n.line.count,
      for (final c in n.children) c.name: c.count,
    },
  };

  group('§5.11.12 줄 개수 [확인]', () {
    test('§5.11.12 예: Personal 2·Work 2 — 미완료만 센다 (완료·삭제 제외)', () {
      final tree = build(
        MenuInputs(
          lists: const [inbox, personal, work],
          today: today,
          tasks: [
            task('a', 'personal'),
            task('b', 'personal'),
            task('c', 'personal', status: 2),
            task('d', 'work'),
            task('e', 'work'),
            task('f', 'work', deleted: DateTime.utc(2026, 12, 1)),
            task('g', 'work', status: -1),
          ],
        ),
      );
      final c = counts(tree);
      expect(c['Personal'], 2);
      expect(c['Work'], 2);
      expect(c['기본함'], 0);
    });

    test('§5.11.12 하위 할 일·노트도 센다', () {
      final tree = build(
        MenuInputs(
          lists: const [inbox, personal],
          today: today,
          tasks: [
            task('a', 'personal'),
            task('b', 'personal', parent: 'a'),
            task('c', 'personal', note: true),
            task('d', 'personal', parent: 'a', status: 2),
          ],
        ),
      );
      expect(counts(tree)['Personal'], 3);
    });

    test('§5.11.12 폴더 줄의 개수는 안에 든 목록의 합이고, 보관한 목록은 뺀다', () {
      const group = MenuGroupRow(id: 'g1', name: '폴더', sortOrder: 5);
      const inA = MenuListRow(id: 'x', name: 'X', groupId: 'g1');
      const inB = MenuListRow(id: 'y', name: 'Y', groupId: 'g1');
      const closed = MenuListRow(
        id: 'z',
        name: 'Z',
        groupId: 'g1',
        isClosed: true,
      );
      final tree = build(
        MenuInputs(
          lists: const [inbox, inA, inB, closed],
          groups: const [group],
          today: today,
          tasks: [
            task('a', 'x'),
            task('b', 'y'),
            task('c', 'y'),
            task('d', 'z'),
          ],
        ),
      );
      expect(tree.lists, hasLength(1));
      expect(tree.lists.single.isGroup, isTrue);
      expect(tree.lists.single.line.count, 3);
      expect([for (final c in tree.lists.single.children) c.name], ['X', 'Y']);
    });

    test('§5.11.12 전체·오늘 줄은 §5.11.2 조건으로 센다 (오늘은 시작 날짜가 있는 미완료)', () {
      final tree = build(
        MenuInputs(
          lists: const [inbox, personal],
          today: today,
          tasks: [
            task('a', 'personal', start: today),
            task('b', 'personal'),
            task('c', 'personal', start: DateTime.utc(2026, 12, 10)),
          ],
        ),
      );
      final c = counts(tree);
      expect(c['전체'], 3);
      expect(c['오늘'], 1);
      expect(c['내일'], 1);
    });

    test('§5.11.12 태그 줄은 그 태그가 붙은 미완료 개수, 태그 묶음 개수는 중복 없이 센다', () {
      final tree = build(
        MenuInputs(
          lists: const [inbox],
          tags: const [
            MenuTagRow(id: 't1', name: 'home'),
            MenuTagRow(id: 't2', name: 'work'),
          ],
          today: today,
          tasks: [
            task('a', 'inbox', tags: const ['home', 'work']),
            task('b', 'inbox', tags: const ['home']),
            task('c', 'inbox', tags: const ['home'], status: 2),
          ],
        ),
      );
      final c = counts(tree);
      expect(c['home'], 2);
      expect(c['work'], 1);
      expect(tree.tagsCount, 2);
    });
  });

  group('§5.11.12 메뉴 구성 [확인]', () {
    test('§5.11.12 보이기 값이 없으면 전체·오늘·내일·다음 7일이 모두 나온다 (키 없음 → 보이기)', () {
      final tree = build(
        MenuInputs(lists: const [inbox], today: today),
      );
      expect([for (final l in tree.smart) l.name], ['전체', '오늘', '내일', '다음 7일']);
      expect(tree.showTags, isTrue);
      expect(tree.inbox?.name, '기본함');
    });

    test('§5.11.12 새 계정 기본(전체·내일·다음 7일 숨기기): 오늘만 나온다, 태그 숨기기면 태그 줄이 없다', () {
      final tree = build(
        MenuInputs(
          lists: const [inbox],
          today: today,
          visibility: const {
            'all': 'hide',
            'tomorrow': 'hide',
            'week': 'hide',
            'tags': 'hide',
          },
        ),
      );
      expect([for (final l in tree.smart) l.name], ['오늘']);
      expect(tree.showTags, isFalse);
    });

    test('§5.11.12 일반 목록 4개 → 구분선 없음, 5개 → 구분선 (그룹 안 목록도 센다)', () {
      List<MenuListRow> many(int n) => [
        inbox,
        for (var i = 0; i < n; i++)
          MenuListRow(id: 'l$i', name: 'L$i', sortOrder: i.toDouble()),
      ];
      expect(build(MenuInputs(lists: many(4), today: today)).divider, isFalse);
      expect(build(MenuInputs(lists: many(5), today: today)).divider, isTrue);
      final grouped = build(
        MenuInputs(
          lists: [
            inbox,
            for (var i = 0; i < 4; i++) MenuListRow(id: 'l$i', name: 'L$i'),
            const MenuListRow(id: 'g', name: 'G', groupId: 'g1'),
          ],
          groups: const [MenuGroupRow(id: 'g1', name: '폴더')],
          today: today,
        ),
      );
      expect(grouped.divider, isTrue);
      // 폴더 자신은 일반 목록이 아니라서 세지 않는다: 일반 목록 3개 + 폴더 안 1개 = 4개 → 없음.
      final four = build(
        MenuInputs(
          lists: [
            inbox,
            for (var i = 0; i < 3; i++) MenuListRow(id: 'l$i', name: 'L$i'),
            const MenuListRow(id: 'g', name: 'G', groupId: 'g1'),
          ],
          groups: const [MenuGroupRow(id: 'g1', name: '폴더')],
          today: today,
        ),
      );
      expect(four.divider, isFalse);
    });

    test('§5.11.12 보관한 목록은 메뉴에 나오지 않고, 목록과 폴더는 정렬 순서대로 섞인다', () {
      final tree = build(
        MenuInputs(
          lists: const [
            inbox,
            MenuListRow(id: 'a', name: 'A', sortOrder: 3),
            MenuListRow(id: 'b', name: 'B', sortOrder: 1, isClosed: true),
          ],
          groups: const [MenuGroupRow(id: 'g1', name: '폴더', sortOrder: 2)],
          today: today,
        ),
      );
      expect([for (final n in tree.lists) n.line.name], ['폴더', 'A']);
    });
  });

  group('§5.11.12 고정 [확인]', () {
    const pinsAll = [
      MenuPinRow(type: 'smartList', refId: 'today', position: 0),
      MenuPinRow(type: 'list', refId: 'work', position: 1),
      MenuPinRow(type: 'tag', refId: 'home', position: 2),
    ];

    test('§5.11.12 저장된 순서(position)대로 고정 영역에 나오고, 원래 자리에서는 빠진다', () {
      final tree = build(
        MenuInputs(
          lists: const [inbox, personal, work],
          tags: const [MenuTagRow(id: 't', name: 'home')],
          pins: const [
            MenuPinRow(type: 'list', refId: 'work', position: 1),
            MenuPinRow(type: 'smartList', refId: 'today', position: 0),
          ],
          today: today,
        ),
      );
      expect([for (final l in tree.pinned) l.name], ['오늘', 'Work']);
      expect(tree.pinned.every((l) => l.pinned), isTrue);
      expect([for (final l in tree.smart) l.name], ['전체', '내일', '다음 7일']);
      expect([for (final n in tree.lists) n.line.name], ['Personal']);
    });

    test('§5.11.12 저장 목록에 없는 항목(지운 목록·태그·폴더)은 뺀다, 모르는 유형도 뺀다', () {
      final targets = pinnedTargets(
        MenuInputs(
          lists: const [inbox, personal],
          tags: const [],
          pins: const [
            ...pinsAll,
            MenuPinRow(type: 'listGroup', refId: 'gone', position: 3),
            MenuPinRow(type: 'weird', refId: 'x', position: 4),
            MenuPinRow(type: 'smartList', refId: 'upcoming', position: 5),
          ],
          today: today,
        ),
      );
      expect(targets, [MenuTarget.smart(SpecialList.today)]);
    });

    test('§5.11.12 같은 대상이 두 번 저장돼 있으면 앞의 것만 (서버 id 가 새로 매겨지는 R13 도중의 중복)', () {
      final targets = pinnedTargets(
        MenuInputs(
          lists: const [inbox, work],
          pins: const [
            MenuPinRow(type: 'list', refId: 'work', position: 0),
            MenuPinRow(type: 'list', refId: 'work', position: 1),
          ],
          today: today,
        ),
      );
      expect(targets, [MenuTarget.list('work')]);
    });

    test('§5.11.12 기본함을 가리키는 고정 → 기본함 줄 (list 유형 + 기본함 id)', () {
      final input = MenuInputs(
        lists: const [inbox],
        pins: const [MenuPinRow(type: 'list', refId: 'inbox')],
        today: today,
      );
      expect(pinnedTargets(input), [MenuTarget.inbox]);
      expect(pinItemOf(MenuTarget.inbox, input), (type: 'list', id: 'inbox'));
    });

    test(
      '§5.11.12 고정/고정 취소: 이미 있으면 빼고(고정 취소), 없으면 맨 뒤에 더한다(고정됨), 나머지 순서는 그대로',
      () {
        final input = MenuInputs(
          lists: const [inbox, personal, work],
          tags: const [MenuTagRow(id: 't', name: 'home')],
          pins: pinsAll,
          today: today,
        );
        expect(toggledPins(MenuTarget.list('work'), input), [
          MenuTarget.smart(SpecialList.today),
          MenuTarget.tag('home'),
        ]);
        expect(toggledPins(MenuTarget.list('personal'), input), [
          MenuTarget.smart(SpecialList.today),
          MenuTarget.list('work'),
          MenuTarget.tag('home'),
          MenuTarget.list('personal'),
        ]);
      },
    );

    test('§5.11.12 고정 저장에 보낼 항목: 특수 목록·목록·폴더·태그 유형 이름 (spec §7.5)', () {
      final input = MenuInputs(
        lists: const [inbox, work],
        today: today,
      );
      expect(pinItemOf(MenuTarget.smart(SpecialList.week), input), (
        type: 'smartList',
        id: 'week',
      ));
      expect(pinItemOf(MenuTarget.list('work'), input), (
        type: 'list',
        id: 'work',
      ));
      expect(pinItemOf(MenuTarget.group('g1'), input), (
        type: 'listGroup',
        id: 'g1',
      ));
      expect(pinItemOf(MenuTarget.tag('home'), input), (
        type: 'tag',
        id: 'home',
      ));
    });
  });

  group('§5.11.12 숨김 설정인 특수 목록을 열 때 [확인]', () {
    test('§5.11.12 숨기기인 오늘을 열면 기본함 내용 (예정·태그 제외)', () {
      final input = MenuInputs(
        lists: const [inbox, work],
        today: today,
        visibility: const {'today': 'hide'},
        tasks: [
          task('a', 'inbox'),
          task('b', 'work', start: today),
        ],
      );
      final target = effectiveTarget(
        MenuTarget.smart(SpecialList.today),
        input,
      );
      expect(target, MenuTarget.inbox);
      expect([for (final t in tasksOfTarget(target, input)) t.id], ['a']);
    });

    test('§5.11.12 자동이고 비었으면 기본함, 자동인데 할 일이 있으면 그대로', () {
      final empty = MenuInputs(
        lists: const [inbox],
        today: today,
        visibility: const {'week': 'auto'},
      );
      expect(
        effectiveTarget(MenuTarget.smart(SpecialList.week), empty),
        MenuTarget.inbox,
      );
      final filled = MenuInputs(
        lists: const [inbox],
        today: today,
        visibility: const {'week': 'auto'},
        tasks: [task('a', 'inbox', start: today)],
      );
      expect(
        effectiveTarget(MenuTarget.smart(SpecialList.week), filled),
        MenuTarget.smart(SpecialList.week),
      );
    });

    test('§5.11.12 보이기이면 그대로, 목록·태그는 처리 대상이 아니다', () {
      final input = MenuInputs(lists: const [inbox, work], today: today);
      expect(
        effectiveTarget(MenuTarget.smart(SpecialList.all), input),
        MenuTarget.smart(SpecialList.all),
      );
      expect(
        effectiveTarget(MenuTarget.list('work'), input),
        MenuTarget.list('work'),
      );
      expect(
        effectiveTarget(MenuTarget.tag('home'), input),
        MenuTarget.tag('home'),
      );
    });
  });
}
