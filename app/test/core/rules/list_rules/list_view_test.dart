import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';

import 'date_data.dart';

/// 목록 화면 줄 만들기 (spec §5.11.2·§5.11.9·§4.5, 4A-2 계약 단계 2·5장 날짜 데이터 d1~d11·H-a·H-d).
/// 글자는 `screen_strings.dart` 에서 받는 값을 같은 글자로 옮겨 두었다 (순수 규칙 테스트라 앱 문구 파일은 가져오지 않는다).
const _texts = RowDateTexts(today: '오늘', tomorrow: '내일', other: _other);
String _other(int month, int day) => '$month월 $day일';
const _headers = HeaderTexts(
  weekdayName: _weekday,
  today: _today,
  tomorrow: _tomorrow,
  priorityName: _priority,
);
String _weekday(int w) => const ['월', '화', '수', '목', '금', '토', '일'][w - 1];
String _today(String w) => '$w, 오늘';
String _tomorrow(String w) => '$w, 내일';
String _priority(int step) => const {5: '높음', 3: '중간', 1: '낮음', 0: '없음'}[step]!;

MenuTaskRow _task(
  DateRowData d, {
  int priority = 0,
  List<String> tags = const [],
  bool collapsed = false,
  double sortOrder = 0,
}) => MenuTaskRow(
  id: d.name,
  listId: 'inbox',
  title: d.name,
  start: d.start,
  due: d.due,
  isAllDay: d.isAllDay,
  priority: priority,
  tags: tags,
  isCollapsed: collapsed,
  sortOrder: sortOrder,
);

MenuInputs _inputs({
  List<MenuTaskRow>? tasks,
  List<MenuChecklistRow> checklist = const [],
  bool showChecklist = false,
  Map<String, Map<String, String>> viewSettings = const {},
}) {
  return MenuInputs(
    lists: const [MenuListRow(id: 'inbox', name: '받은편지함', isInbox: true)],
    tasks: tasks ?? [for (final d in dateRows) _task(d)],
    checklistItems: checklist,
    showChecklistItems: showChecklist,
    viewSettings: viewSettings,
    today: today,
    me: 'me',
  );
}

ListViewModel _build(
  MenuInputs input,
  MenuTarget target, {
  ListViewSettings? settings,
}) => buildListView(
  input: input,
  target: target,
  dateTexts: _texts,
  settings: settings,
);

List<String> _titles(ViewSection s) => [
  for (final r in s.rows) r.task?.title ?? 'ci:${r.checklist!.title}',
];
String _headerText(ViewSection s) =>
    sectionHeaderText(s.header!, _headers, today: today);

void main() {
  group('§5.11.2 오늘 목록 (d1~d11, 5장 날짜 데이터 표 「오늘 목록」 열)', () {
    final todayView = _build(_inputs(), MenuTarget.smart(SpecialList.today));

    test('§5.11.2 d1·d2·d5·d6·d7·d8 만 있고 d3·d4·d9·d10·d11 은 없다', () {
      final names = _titles(todayView.sections.single).toSet();
      expect(names, {'d1', 'd2', 'd5', 'd6', 'd7', 'd8'});
    });

    test(
      '§5.11.2 행 오른쪽 글자: d1 12월 9일·d2 오늘·d5 12월 12일·d6 12월 12일·d7 내일·d8 12월 8일 (Q95 (1))',
      () {
        final labels = {
          for (final r in todayView.sections.single.rows)
            r.task!.title: r.dateLabel,
        };
        expect(labels, {
          'd1': '12월 9일',
          'd2': '오늘',
          'd5': '12월 12일',
          'd6': '12월 12일',
          'd7': '내일',
          'd8': '12월 8일',
        });
      },
    );

    test('§5.11.9 오늘의 기본은 그룹 없음 = 머리글 없는 한 구간 (K2 (c))', () {
      expect(todayView.sections, hasLength(1));
      expect(todayView.sections.single.header, isNull);
      expect(todayView.settings.group, SortKey.none);
      expect(todayView.settings.sort, SortKey.priority);
    });

    test(
      '§4.5 §5.11.9 기본 정렬 우선순위: 큰 값이 앞이고 같으면 사용자 지정 순서 (d2 5 → d5 3 → d6 1 → 나머지)',
      () {
        final tasks = [
          _task(dateRows[0]), // d1 0
          _task(dateRows[1], priority: 5), // d2
          _task(dateRows[4], priority: 3), // d5
          _task(dateRows[5], priority: 1), // d6
          _task(dateRows[6]), // d7 0
        ];
        final view = _build(
          _inputs(tasks: tasks),
          MenuTarget.smart(SpecialList.today),
        );
        expect(_titles(view.sections.single), ['d2', 'd5', 'd6', 'd1', 'd7']);
      },
    );
  });

  group('§5.11.2 H-a 내일 목록: 모든 행이 「내일」 (계약 5장 「내일 목록 행」 열)', () {
    final view = _build(_inputs(), MenuTarget.smart(SpecialList.tomorrow));

    test('§5.11.2 d3·d4·d5·d6·d7 만 있다', () {
      expect(_titles(view.sections.single).toSet(), {
        'd3',
        'd4',
        'd5',
        'd6',
        'd7',
      });
    });

    test('§5.11.2 [확인] 다섯 행의 오른쪽 글자가 모두 「내일」이다 (걸친 d5·d6·d7 도)', () {
      expect({for (final r in view.sections.single.rows) r.dateLabel}, {'내일'});
    });

    test('§5.11.2 같은 데이터가 오늘 목록에서는 d5·d6 「12월 12일」, d7 「내일」이라 두 규칙이 구별된다', () {
      final todayView = _build(_inputs(), MenuTarget.smart(SpecialList.today));
      final labels = {
        for (final r in todayView.sections.single.rows)
          r.task!.title: r.dateLabel,
      };
      expect(labels['d5'], '12월 12일');
      expect(labels['d7'], '내일');
    });
  });

  group('§5.11.2 H-d 다음 7일 (5장 날짜 데이터 표 「다음 7일」 열)', () {
    // d4 에 태그 home, d2 우선순위 5, d9 는 접고 하위 할 일 1개.
    final tasks = [
      for (final d in dateRows)
        _task(
          d,
          priority: d.name == 'd2' ? 5 : 0,
          tags: d.name == 'd4' ? const ['home'] : const [],
          collapsed: d.name == 'd9',
        ),
      const MenuTaskRow(
        id: 'd9-child',
        listId: 'inbox',
        title: 'd9 하위',
        parentId: 'd9',
      ),
    ];
    final view = _build(
      _inputs(tasks: tasks),
      MenuTarget.smart(SpecialList.week),
    );

    test(
      '§5.11.2 H-d 머리글 순서와 개수: 기한 초과 2 · 목, 오늘 4 · 금, 내일 2 · 화, 12월 15일 1 · 수, 12월 16일 2(d9 + 접힌 하위)',
      () {
        final got = [for (final s in view.sections) (_headerText(s), s.count)];
        expect(got, [
          ('기한 초과', 2),
          ('목, 오늘', 4),
          ('금, 내일', 2),
          ('화, 12월 15일', 1),
          ('수, 12월 16일', 2),
        ]);
      },
    );

    test('§5.11.2 H-d (가) 지난 하루 할 일(d1)·이미 끝난 기간 할 일(d8)은 「기한 초과」 한 구간', () {
      expect(_titles(view.sections.first).toSet(), {'d1', 'd8'});
    });

    test(
      '§5.11.2 H-d (나) 이미 시작했고 안 끝난 d5·d6·d7 은 오늘 머리글, 창 안에서 시작해 창 밖에서 끝나는 d11 은 시작 날짜 머리글',
      () {
        final byHeader = {
          for (final s in view.sections) _headerText(s): _titles(s).toSet(),
        };
        expect(byHeader['목, 오늘'], {'d2', 'd5', 'd6', 'd7'});
        expect(byHeader['화, 12월 15일'], {'d11'});
      },
    );

    test('§5.11.2 H-d (다) 8일 뒤 d10 은 목록에 없고 창 밖 날짜(12월 19일 등)의 머리글은 0개다', () {
      final all = [for (final s in view.sections) ..._titles(s)];
      expect(all, isNot(contains('d10')));
      expect(
        [
          for (final s in view.sections) _headerText(s),
        ].where((t) => t.contains('12월 19일') || t.contains('12월 18일')),
        isEmpty,
      );
    });

    test(
      '§5.11.2 N2 다음 7일의 행 글자는 머리글의 날과 같다: d11 머리글 12월 15일 → 행 글자도 12월 15일 (자기 날짜 12월 19일이 아니다)',
      () {
        final row = view.sections
            .expand((s) => s.rows)
            .firstWhere((r) => r.task!.title == 'd11');
        expect(row.dateLabel, '12월 15일');
      },
    );

    test(
      '§5.11.2 N2 「기한 초과」 줄만 자기 날짜를 보인다 (d1 12월 9일·d8 12월 8일), 같은 데이터가 오늘 목록에서는 자기 날짜 그대로다',
      () {
        final overdue = view.sections.first.rows;
        expect(
          {for (final r in overdue) r.task!.title: r.dateLabel},
          {'d1': '12월 9일', 'd8': '12월 8일'},
        );
        final todayView = _build(
          _inputs(tasks: tasks),
          MenuTarget.smart(SpecialList.today),
        );
        final todayLabels = {
          for (final r in todayView.sections.expand((s) => s.rows))
            r.task?.title: r.dateLabel,
        };
        expect(todayLabels['d5'], '12월 12일');
        expect(todayLabels['d7'], '내일');
      },
    );

    test(
      '§5.11.2 N2 행 날짜는 그룹을 없음으로 바꿔도 같다: 다음 7일 행은 머리글이 있을 자리의 날을 보인다 (정렬·글자·머리글이 한 값)',
      () {
        final settings = viewSettingsOf(
          MenuTarget.smart(SpecialList.week),
          _inputs(tasks: tasks),
        );
        final none = buildListView(
          input: _inputs(tasks: tasks),
          target: MenuTarget.smart(SpecialList.week),
          dateTexts: _texts,
          settings: ListViewSettings(
            sort: settings.sort,
            group: SortKey.none,
            descending: settings.descending,
          ),
        );
        final labels = {
          for (final r in none.sections.expand((s) => s.rows))
            r.task!.title: r.dateLabel,
        };
        expect(labels['d5'], '오늘');
        expect(labels['d11'], '12월 15일');
        expect(labels['d1'], '12월 9일', reason: '기한 초과 줄은 자기 날짜');
      },
    );

    test(
      '§5.11.2 N2 날짜 정렬은 화면에 보이는 날을 따른다: 다음 7일에서 「오늘」로 보이는 d2·d5·d6·d7 은 같은 날이라 사용자 지정 순서로 갈린다 (d7 의 자기 날짜는 내일이어도 d5 앞)',
      () {
        const orders = {'d7': 1.0, 'd5': 2.0, 'd6': 3.0, 'd2': 4.0};
        final custom = [
          for (final d in dateRows) _task(d, sortOrder: orders[d.name] ?? 9),
        ];
        final v = buildListView(
          input: _inputs(tasks: custom),
          target: MenuTarget.smart(SpecialList.week),
          dateTexts: _texts,
          settings: const ListViewSettings(
            sort: SortKey.dueDate,
            group: SortKey.dueDate,
            descending: false,
          ),
        );
        final todaySection = v.sections.firstWhere(
          (s) => s.rows.length == 4 && s.rows.every((r) => r.dateLabel == '오늘'),
        );
        expect(_titles(todaySection), ['d7', 'd5', 'd6', 'd2']);
      },
    );

    test(
      '§5.11.2 N2 행 글자는 표의 「다음 7일」 열 그대로 (d1 12월 9일 · d2·d5·d6·d7 오늘 · d3·d4 내일 · d8 12월 8일 · d9 12월 16일 · d11 12월 15일)',
      () {
        final labels = {
          for (final r in view.sections.expand((s) => s.rows))
            r.task!.title: r.dateLabel,
        };
        for (final d in dateRows.where((d) => d.weekLabel != null)) {
          expect(labels[d.name], d.weekLabel, reason: d.name);
        }
        expect(labels['d1'], '12월 9일');
        expect(labels['d2'], '오늘');
        expect(labels['d3'], '내일');
        expect(labels['d4'], '내일');
        expect(labels['d5'], '오늘');
        expect(labels['d6'], '오늘');
        expect(labels['d7'], '오늘');
        expect(labels['d8'], '12월 8일');
        expect(labels['d9'], '12월 16일');
        expect(labels['d11'], '12월 15일');
      },
    );

    test(
      '§5.11.2 N2 날짜 글자 색 구분: 「오늘」·「내일」인 줄만 dateIsRelative (d2·d5·d6·d7·d3·d4), 그 밖(d1·d8·d9·d11)은 아니다',
      () {
        final rel = {
          for (final r in view.sections.expand((s) => s.rows))
            r.task!.title: r.dateIsRelative,
        };
        for (final n in ['d2', 'd3', 'd4', 'd5', 'd6', 'd7']) {
          expect(rel[n], isTrue, reason: n);
        }
        for (final n in ['d1', 'd8', 'd9', 'd11']) {
          expect(rel[n], isFalse, reason: n);
        }
      },
    );

    test('§5.11.2 Q83 10 날짜 없는 하위 할 일은 독립 행으로 나오지 않고 접힌 부모의 머리글 개수에만 센다', () {
      final all = [for (final s in view.sections) ..._titles(s)];
      expect(all, isNot(contains('d9 하위')));
      final d9 = view.sections.last.rows.single;
      expect(d9.collapsed, isTrue);
      expect(d9.childCount, 1);
      expect(view.sections.last.count, 2);
    });

    test('§5.11.2 부모를 펼치면 보기에 안 드는 하위 할 일도 들여 쓴 줄로 보이고 머리글 개수는 줄 수다', () {
      final open = [
        for (final t in tasks) t.id == 'd9' ? _task(dateRows[8]) : t,
      ];
      final v = _build(
        _inputs(tasks: open),
        MenuTarget.smart(SpecialList.week),
      );
      final last = v.sections.last;
      expect(_titles(last), ['d9', 'd9 하위']);
      expect(last.rows.last.depth, 1);
      expect(last.count, 1, reason: '펼치면 접힌 하위가 없으므로 개수는 맨 위 줄 하나');
    });
  });

  group('§5.11.2 오늘 목록의 체크리스트 항목 (Q87, 계약 A36b)', () {
    final items = [
      MenuChecklistRow(
        id: 'c1',
        taskId: 'd2',
        title: '오늘 항목',
        start: day(0),
        isAllDay: true,
      ),
      MenuChecklistRow(
        id: 'c2',
        taskId: 'd2',
        title: '내일 항목',
        start: day(1),
        isAllDay: true,
      ),
      MenuChecklistRow(
        id: 'c3',
        taskId: 'd2',
        title: '체크됨',
        start: day(0),
        isAllDay: true,
        isChecked: true,
      ),
    ];

    test(
      '§5.11.2 켜져 있으면 d2 의 오늘 날짜 항목이 d2 바로 아래 한 줄 들여 쓴 행으로 보이고 내일 날짜·체크된 항목은 없다',
      () {
        final view = _build(
          _inputs(checklist: items, showChecklist: true),
          MenuTarget.smart(SpecialList.today),
        );
        final rows = view.sections.single.rows;
        final i = rows.indexWhere((r) => r.task?.title == 'd2');
        expect(rows[i + 1].checklist?.title, '오늘 항목');
        expect(rows[i + 1].depth, 1);
        expect(rows[i + 1].dateLabel, '오늘');
        expect(rows.where((r) => r.isChecklist), hasLength(1));
      },
    );

    test('§5.11.2 「하위 할 일 보이기」를 끄면 항목 행이 없다', () {
      final view = _build(
        _inputs(checklist: items, showChecklist: false),
        MenuTarget.smart(SpecialList.today),
      );
      expect(view.sections.single.rows.where((r) => r.isChecklist), isEmpty);
    });

    test('§5.11.2 오늘 목록이 아닌 보기(전체)에는 항목 행이 없다', () {
      final view = _build(
        _inputs(checklist: items, showChecklist: true),
        MenuTarget.smart(SpecialList.all),
      );
      expect(view.sections.single.rows.where((r) => r.isChecklist), isEmpty);
    });
  });

  group('§4.5 하위 할 일 줄과 접기 (ITEM-138)', () {
    MenuInputs input({bool collapsed = false}) => MenuInputs(
      lists: const [MenuListRow(id: 'inbox', name: '받은편지함', isInbox: true)],
      tasks: [
        MenuTaskRow(
          id: 'p',
          listId: 'inbox',
          title: '부모',
          isCollapsed: collapsed,
          sortOrder: 1,
        ),
        const MenuTaskRow(
          id: 'c1',
          listId: 'inbox',
          title: '자식1',
          parentId: 'p',
          sortOrder: 1,
        ),
        const MenuTaskRow(
          id: 'c2',
          listId: 'inbox',
          title: '자식2',
          parentId: 'p',
          sortOrder: 2,
        ),
        const MenuTaskRow(
          id: 'g',
          listId: 'inbox',
          title: '손자',
          parentId: 'c1',
        ),
        const MenuTaskRow(id: 'x', listId: 'inbox', title: '다른', sortOrder: 5),
      ],
      today: today,
      me: 'me',
    );

    test('§4.5 하위 할 일은 부모 아래에 들여 쓴 줄로 나오고 맨 위 줄 수에는 안 센다', () {
      final view = _build(input(), MenuTarget.inbox);
      final rows = view.sections.single.rows;
      expect(
        [for (final r in rows) (r.task!.title, r.depth)],
        [('부모', 0), ('자식1', 1), ('손자', 2), ('자식2', 1), ('다른', 0)],
      );
      expect(view.total, 2);
      expect(rows.first.childCount, 3, reason: '손자까지');
    });

    test('§4.5 접으면 하위 줄이 없고 머리글 없는 구간의 개수는 접힌 하위 할 일을 더한다 (Q83 10)', () {
      final view = _build(input(collapsed: true), MenuTarget.inbox);
      expect(
        [for (final r in view.sections.single.rows) r.task!.title],
        ['부모', '다른'],
      );
      expect(view.sections.single.count, 2 + 3);
      expect(view.sections.single.rows.first.collapsed, isTrue);
    });
  });

  group('§5.11.9 저장된 정렬·그룹 설정 읽기 (K1·K2·R11)', () {
    test('§5.11.9 일반 목록: lists 행의 group_by·sort_by·sort_dir 글자를 읽는다', () {
      final input = MenuInputs(
        lists: const [
          MenuListRow(
            id: 'l1',
            name: 'Work',
            groupBy: 'priority',
            sortBy: 'title',
            sortDir: 'desc',
          ),
          MenuListRow(id: 'inbox', name: '받은편지함', isInbox: true),
        ],
        today: today,
      );
      expect(
        viewSettingsOf(MenuTarget.list('l1'), input),
        const ListViewSettings(
          group: SortKey.priority,
          sort: SortKey.title,
          descending: true,
        ),
      );
      expect(
        viewSettingsOf(MenuTarget.inbox, input),
        const ListViewSettings(
          group: SortKey.none,
          sort: SortKey.customOrder,
          descending: false,
        ),
      );
    });

    test('§5.11.9 K2 (b) 그룹 「사용자 설정」(custom)은 머리글 없이 그린다 = 없음과 같다', () {
      final input = MenuInputs(
        lists: const [MenuListRow(id: 'l1', name: 'Work', groupBy: 'custom')],
        today: today,
      );
      expect(viewSettingsOf(MenuTarget.list('l1'), input).group, SortKey.none);
    });

    test('§5.11.9 모르는 글자는 기본값이다 (정렬은 사용자 설정, 그룹은 없음)', () {
      final input = MenuInputs(
        lists: const [
          MenuListRow(
            id: 'l1',
            name: 'Work',
            groupBy: '???',
            sortBy: '???',
            sortDir: '???',
          ),
        ],
        today: today,
      );
      expect(
        viewSettingsOf(MenuTarget.list('l1'), input),
        const ListViewSettings(
          group: SortKey.none,
          sort: SortKey.customOrder,
          descending: false,
        ),
      );
    });

    test(
      '§5.11.9 K2 (c) 특수 보기의 기본: 오늘·전체·내일 = 그룹 없음·우선순위, 다음 7일 = 그룹 날짜·우선순위, 태그·폴더 = 그룹 목록·우선순위',
      () {
        final input = _inputs();
        ListViewSettings of(MenuTarget t) => viewSettingsOf(t, input);
        expect(
          of(MenuTarget.smart(SpecialList.today)),
          const ListViewSettings(
            group: SortKey.none,
            sort: SortKey.priority,
            descending: true,
          ),
        );
        expect(of(MenuTarget.smart(SpecialList.all)).group, SortKey.none);
        expect(of(MenuTarget.smart(SpecialList.tomorrow)).group, SortKey.none);
        expect(of(MenuTarget.smart(SpecialList.week)).group, SortKey.dueDate);
        expect(of(MenuTarget.tag('home')).group, SortKey.list);
        expect(of(MenuTarget.group('g1')).group, SortKey.list);
      },
    );

    test(
      '§5.11.9 K1 특수 보기의 저장 값은 user_settings.data.listView.views.smart:today 에서 읽고, 태그는 이름이 아니라 ID 키다',
      () {
        final input = MenuInputs(
          lists: const [],
          tags: const [MenuTagRow(id: 'tag-1', name: 'home')],
          viewSettings: const {
            'smart:today': {
              'groupBy': 'priority',
              'sortBy': 'dueDate',
              'sortDir': 'desc',
            },
            'tag:tag-1': {'groupBy': 'none', 'sortBy': 'title'},
          },
          today: today,
        );
        expect(
          viewSettingsOf(MenuTarget.smart(SpecialList.today), input),
          const ListViewSettings(
            group: SortKey.priority,
            sort: SortKey.dueDate,
            descending: true,
          ),
        );
        expect(settingsKeyOf(MenuTarget.tag('home'), input), 'tag:tag-1');
        expect(
          viewSettingsOf(MenuTarget.tag('home'), input),
          const ListViewSettings(
            group: SortKey.none,
            sort: SortKey.title,
            descending: false,
          ),
        );
      },
    );
  });

  group('§5.11.9 묶음 구간과 정렬 연결', () {
    test('§5.11.9 그룹 우선 순위: 높음·중간·낮음·없음 머리글 (d2 5 · d5 3 · d6 1 · 나머지 0)', () {
      final tasks = [
        _task(dateRows[0]),
        _task(dateRows[1], priority: 5),
        _task(dateRows[4], priority: 3),
        _task(dateRows[5], priority: 1),
        _task(dateRows[6]),
      ];
      final view = _build(
        _inputs(tasks: tasks),
        MenuTarget.smart(SpecialList.today),
        settings: const ListViewSettings(
          group: SortKey.priority,
          sort: SortKey.priority,
          descending: true,
        ),
      );
      expect(
        [for (final s in view.sections) _headerText(s)],
        ['높음', '중간', '낮음', '없음'],
      );
      expect(_titles(view.sections.last).toSet(), {'d1', 'd7'});
    });

    test('§5.11.9 N1 오늘의 그룹 「날짜」는 지난 날짜도 그 날짜 머리글이다 (기한 초과로 모으지 않는다)', () {
      final view = _build(
        _inputs(),
        MenuTarget.smart(SpecialList.today),
        settings: const ListViewSettings(
          group: SortKey.dueDate,
          sort: SortKey.dueDate,
          descending: false,
        ),
      );
      final headers = [for (final s in view.sections) _headerText(s)];
      expect(headers, [
        '화, 12월 8일',
        '수, 12월 9일',
        '목, 오늘',
        '금, 내일',
        '토, 12월 12일',
      ]);
      expect(headers, isNot(contains('기한 초과')));
    });

    test(
      '§5.11.9 정렬 「날짜」(오름)는 행 날짜의 날 단위: d8 → d1 → d2 → d7 → d5·d6 (같은 날은 사용자 지정 순서, 5장 A40c)',
      () {
        final view = _build(
          _inputs(),
          MenuTarget.smart(SpecialList.today),
          settings: const ListViewSettings(
            group: SortKey.none,
            sort: SortKey.dueDate,
            descending: false,
          ),
        );
        expect(_titles(view.sections.single), [
          'd8',
          'd1',
          'd2',
          'd7',
          'd5',
          'd6',
        ]);
      },
    );

    test('§5.11.9 H-a 내일 목록에서 「날짜」 정렬은 다섯 행이 모두 같은 날이라 사용자 지정 순서와 같다', () {
      final tasks = [
        for (var i = 0; i < dateRows.length; i++)
          MenuTaskRow(
            id: dateRows[i].name,
            listId: 'inbox',
            title: dateRows[i].name,
            start: dateRows[i].start,
            due: dateRows[i].due,
            isAllDay: dateRows[i].isAllDay,
            sortOrder: (dateRows.length - i).toDouble(),
          ),
      ];
      final byDate = _build(
        _inputs(tasks: tasks),
        MenuTarget.smart(SpecialList.tomorrow),
        settings: const ListViewSettings(
          group: SortKey.none,
          sort: SortKey.dueDate,
          descending: false,
        ),
      );
      final byCustom = _build(
        _inputs(tasks: tasks),
        MenuTarget.smart(SpecialList.tomorrow),
        settings: const ListViewSettings(
          group: SortKey.none,
          sort: SortKey.customOrder,
          descending: false,
        ),
      );
      expect(
        _titles(byDate.sections.single),
        _titles(byCustom.sections.single),
      );
    });

    test('§4.10 사용자 지정 순서: sort_orders 의 그 보기 값이 tasks.sort_order 를 이긴다', () {
      final input = MenuInputs(
        lists: const [MenuListRow(id: 'inbox', name: '받은편지함', isInbox: true)],
        tasks: const [
          MenuTaskRow(id: 'a', listId: 'inbox', title: 'A', sortOrder: 1),
          MenuTaskRow(id: 'b', listId: 'inbox', title: 'B', sortOrder: 2),
          MenuTaskRow(id: 'c', listId: 'inbox', title: 'C', sortOrder: 3),
        ],
        sortOrders: const {
          'list:inbox': {'c': 0.5},
        },
        today: today,
      );
      expect(_titles(_build(input, MenuTarget.inbox).sections.single), [
        'C',
        'A',
        'B',
      ]);
    });

    test('§5.11.9 목록 그룹: 태그·폴더 보기의 기본은 소속 목록별 머리글 (07-tag·08-group)', () {
      final input = MenuInputs(
        lists: const [
          MenuListRow(id: 'inbox', name: '받은편지함', isInbox: true),
          MenuListRow(id: 'l1', name: 'Work', sortOrder: 1),
        ],
        tags: const [MenuTagRow(id: 'tag-1', name: 'important')],
        tasks: const [
          MenuTaskRow(id: 'a', listId: 'l1', title: 'A', tags: ['important']),
          MenuTaskRow(
            id: 'b',
            listId: 'inbox',
            title: 'B',
            tags: ['important'],
          ),
        ],
        today: today,
      );
      final view = buildListView(
        input: input,
        target: MenuTarget.tag('important'),
        dateTexts: _texts,
        inboxName: '기본함',
      );
      expect([for (final s in view.sections) _headerText(s)], ['기본함', 'Work']);
    });
  });

  test('§5.11.2 줄 열쇠는 같은 할 일이 두 구간(태그 그룹)에 나와도 서로 다르다', () {
    final input = MenuInputs(
      lists: const [MenuListRow(id: 'inbox', name: '받은편지함', isInbox: true)],
      tasks: const [
        MenuTaskRow(id: 'a', listId: 'inbox', title: 'A', tags: ['x', 'y']),
      ],
      today: today,
    );
    final view = _build(
      input,
      MenuTarget.inbox,
      settings: const ListViewSettings(
        group: SortKey.tag,
        sort: SortKey.customOrder,
        descending: false,
      ),
    );
    final keys = [
      for (final s in view.sections)
        for (final r in s.rows) r.key,
    ];
    expect(keys.toSet(), hasLength(2));
  });
}
