/// 목록 화면이 그릴 줄 만들기 — 고른 보기의 할 일을 정렬하고 묶고 하위 할 일을 들여 쓴 줄로 펼친다
/// (spec §5.11.2·§5.11.9·§4.5, 4A-2 계약 단계 2·H-a·H-d·K2). 순수 Dart (Flutter·저장소를 가져오지 않는다).
///
/// 화면은 메뉴와 같은 입력 [MenuInputs] 와 고른 대상을 넘기고, 돌려받은 구간·줄을 그대로 그린다. 규칙은 다른 파일에 있다:
/// 어떤 할 일이 그 보기에 드는가 → `menu_model.dart` 의 [tasksOfTarget], 정렬 → `sort_group.dart`, 행 날짜 → `task_date_label.dart`,
/// 머리글 구간 → `group_sections.dart`, 저장된 정렬·그룹 글자 → `sort_choices.dart`, 사용자 지정 순서 값 → `custom_order.dart`.
library;

import '../policies/policies.dart';
import '../time/wall_clock.dart';
import 'custom_order.dart';
import 'group_sections.dart';
import 'list_kind.dart';
import 'menu_model.dart';
import 'smart_lists.dart';
import 'sort_choices.dart';
import 'sort_group.dart';
import 'task_date_label.dart';

/// 한 보기의 정렬·그룹·방향.
class ListViewSettings {
  const ListViewSettings({
    required this.group,
    required this.sort,
    required this.descending,
    SortKey? chipGroup,
  }) : chipGroup = chipGroup ?? group;

  /// 그룹 기준 (그리는 쪽). [SortKey.none] 이면 묶지 않는다 (「사용자 설정」 그룹도 같다, [groupCustomBehavesAsNone]).
  final SortKey group;

  /// 저장된 그룹 기준 그대로 (창에서 강조할 칩). 「사용자 설정」은 그리기만 「없음」과 같고 저장값은 `custom` 이다 (K2 (b)).
  final SortKey chipGroup;
  final SortKey sort;
  final bool descending;

  @override
  bool operator ==(Object other) =>
      other is ListViewSettings &&
      other.group == group &&
      other.chipGroup == chipGroup &&
      other.sort == sort &&
      other.descending == descending;

  @override
  int get hashCode => Object.hash(group, chipGroup, sort, descending);

  @override
  String toString() =>
      'ListViewSettings(${chipGroup.name}, ${sort.name}, ${descending ? 'desc' : 'asc'})';
}

/// 보기 종류를 가리키는 키 글자 (`specialViewDefaults` 의 키): 오늘·전체·내일·다음 7일·태그·폴더. 일반 목록은 null.
String? specialViewKindOf(MenuTarget target) {
  if (target.isSmart) {
    return switch (target.smart) {
      SpecialList.all => 'all',
      SpecialList.today => 'today',
      SpecialList.tomorrow => 'tomorrow',
      SpecialList.week => 'week',
      _ => 'today',
    };
  }
  if (target.isTag) {
    return 'tag';
  }
  if (target.isGroup) {
    return 'group';
  }
  return null;
}

/// 일반 목록이 아닌 보기의 `user_settings.data.listView.views` 키 (K1): `smart:today`·`tag:{태그 ID}`·`group:{폴더 ID}`.
/// 태그는 이름이 아니라 ID 다 (고정 항목의 `tag` 가리키는 값은 이름이므로 [MenuInputs.tags] 에서 ID 를 찾는다). 못 찾으면 null.
String? settingsKeyOf(MenuTarget target, MenuInputs input) {
  if (target.isSmart) {
    final id = target.smart?.stringId;
    return id == null ? null : 'smart:$id';
  }
  if (target.isGroup) {
    return 'group:${target.id}';
  }
  if (target.isTag) {
    for (final tag in input.tags) {
      if (tag.name == target.id) {
        return 'tag:${tag.id}';
      }
    }
  }
  return null;
}

/// 그 보기의 정렬·그룹·방향. 일반 목록(기본함 포함)은 `lists` 행의 `group_by`·`sort_by`·`sort_dir`, 그 밖의 보기는
/// `listView.views` 의 값이고 없으면 [specialViewDefaults] (K1·K2). 모르는 글자는 기본값이다 (R11).
ListViewSettings viewSettingsOf(MenuTarget target, MenuInputs input) {
  final kind = specialViewKindOf(target);
  if (kind == null) {
    final list = target == MenuTarget.inbox
        ? input.inboxList
        : input.listById(target.id ?? '');
    final sort = sortKeyFromStored(
      list?.sortBy,
      fallback: defaultSortIsCustomOrder ? SortKey.customOrder : SortKey.none,
    );
    final group = sortKeyFromStored(list?.groupBy, fallback: SortKey.none);
    return ListViewSettings(
      group: _drawnGroup(group),
      chipGroup: group,
      sort: sort,
      descending: descendingFromStored(
        list?.sortDir,
        fallback: defaultDescending(sort),
      ),
    );
  }
  final defaults = specialViewDefaultsOf(kind);
  final key = settingsKeyOf(target, input);
  final stored = key == null ? null : input.viewSettings[key];
  if (stored == null) {
    return ListViewSettings(
      group: _drawnGroup(defaults.group),
      chipGroup: defaults.group,
      sort: defaults.sort.key,
      descending: defaults.sort.descending,
    );
  }
  final sort = sortKeyFromStored(stored['sortBy'], fallback: defaults.sort.key);
  final group = sortKeyFromStored(stored['groupBy'], fallback: defaults.group);
  return ListViewSettings(
    group: _drawnGroup(group),
    chipGroup: group,
    sort: sort,
    descending: descendingFromStored(
      stored['sortDir'],
      fallback: defaultDescending(sort),
    ),
  );
}

/// 「사용자 설정」 그룹은 머리글 없이 그린다 (K2 (b)).
SortKey _drawnGroup(SortKey group) =>
    group == SortKey.customOrder && groupCustomBehavesAsNone
    ? SortKey.none
    : group;

GroupBasis? _basisOf(SortKey group) => switch (group) {
  SortKey.dueDate || SortKey.startDate => GroupBasis.date,
  SortKey.createdAt => GroupBasis.createdDate,
  SortKey.tag => GroupBasis.tag,
  SortKey.priority => GroupBasis.priority,
  SortKey.list => GroupBasis.list,
  _ => null,
};

/// 목록에 그리는 한 줄: 할 일 하나 또는 (오늘 목록의) 체크리스트 항목 하나.
class ViewRow {
  const ViewRow({
    required this.key,
    this.task,
    this.checklist,
    this.depth = 0,
    this.childCount = 0,
    this.collapsed = false,
    this.dateLabel,
    this.dateIsRelative = false,
    this.listId = '',
    this.listColor,
    this.listName = '',
  });

  /// 같은 보기 안에서 이 줄을 가리키는 열쇠 (태그 그룹에서 같은 할 일이 두 구간에 나오므로 구간 열쇠가 붙는다).
  final String key;
  final MenuTaskRow? task;
  final MenuChecklistRow? checklist;

  /// 들여쓰기 단계 (0 = 맨 위 줄).
  final int depth;

  /// 하위 할 일 수(손자까지). 0 이면 접기 표시가 없다.
  final int childCount;

  /// 하위 할 일을 접었는가 (`tasks.is_collapsed`).
  final bool collapsed;

  /// 행 오른쪽 날짜 글자 (없으면 null).
  final String? dateLabel;

  /// 날짜 글자가 「오늘」·「내일」인가 (앱 파랑). 그 밖의 날짜는 보조 글자색이다 (`rowDateOtherColor`).
  final bool dateIsRelative;

  final String listId;

  /// `lists.color` (hex 글자, 없으면 null).
  final String? listColor;
  final String listName;

  bool get isChecklist => checklist != null;
}

/// 구간 하나: 머리글(없으면 null)과 그 아래 줄들, 머리글에 보일 개수(줄 + 접힌 하위 할 일).
class ViewSection {
  const ViewSection({
    required this.header,
    required this.rows,
    required this.count,
  });

  final SectionHeader? header;
  final List<ViewRow> rows;
  final int count;
}

/// 화면이 보여 줄 전체.
class ListViewModel {
  const ListViewModel({
    required this.settings,
    required this.sections,
    required this.total,
  });

  final ListViewSettings settings;
  final List<ViewSection> sections;

  /// 맨 위 줄 수 (하위 할 일 제외).
  final int total;

  bool get isEmpty => sections.every((s) => s.rows.isEmpty);
}

/// [target](숨김 설정이 이미 풀린 실제 대상) 의 줄들을 만든다.
///
/// - 맨 위 줄 = 그 보기에 드는 할 일 가운데 부모가 그 보기에 없는 것. 정렬한 뒤 그룹 기준으로 구간을 나눈다.
/// - 하위 할 일은 부모 아래 들여 쓴다. 부모가 접혀 있으면 줄이 없고 머리글 개수에만 센다 (Q83 10). 보기에 안 드는 하위 할 일도 부모를 펼치면 보인다.
/// - 오늘 목록에서는 [MenuInputs.showChecklistItems] 가 켜져 있으면 오늘 날짜의 체크리스트 항목 줄이 부모 줄 바로 아래에 더해진다 (§5.11.2).
/// - 새 할 일을 넣는 위치는 이 함수가 아니라 `custom_order.dart` 의 규칙이 정한다.
ListViewModel buildListView({
  required MenuInputs input,
  required MenuTarget target,
  required RowDateTexts dateTexts,
  String inboxName = '',
  ListViewSettings? settings,
}) {
  final config = settings ?? viewSettingsOf(target, input);
  final today = startOfDay(input.today);
  final rowView = switch (target.smart) {
    SpecialList.tomorrow => RowDateView.tomorrow,
    SpecialList.week => RowDateView.week,
    _ => RowDateView.general,
  };
  final groupView = switch (target.smart) {
    SpecialList.tomorrow => GroupView.tomorrow,
    SpecialList.week => GroupView.week,
    _ => GroupView.general,
  };

  final found = tasksOfTarget(target, input);
  final foundIds = {for (final t in found) t.id};
  final byId = {for (final t in input.tasks) t.id: t};

  // 하위 할 일: 지워지지 않은 미완료만 (완료·삭제된 하위는 줄이 아니다, 완료 칸은 4단계).
  final children = <String, List<MenuTaskRow>>{};
  for (final t in input.tasks) {
    final parent = t.parentId;
    if (parent != null &&
        t.deletedAt == null &&
        t.status == 0 &&
        byId.containsKey(parent)) {
      children.putIfAbsent(parent, () => []).add(t);
    }
  }
  final roots = [
    for (final t in found)
      if (_isRoot(t, foundIds, byId)) t,
  ];
  final rootIds = {for (final t in roots) t.id};
  for (final list in children.values) {
    list.sort(
      (MenuTaskRow a, MenuTaskRow b) =>
          taskOrderOf(a, input).compareTo(taskOrderOf(b, input)),
    );
  }

  // 정렬.
  String listNameOf(MenuTaskRow t) => t.listId == input.inboxList?.id
      ? inboxName
      : (input.listById(t.listId)?.name ?? '');
  final sortables = [
    for (final t in roots)
      SortableTask(
        id: t.id,
        priority: t.priority,
        tag: t.tags.isEmpty
            ? null
            : (t.tags.toList()..sort(
                    (String a, String b) =>
                        a.toLowerCase().compareTo(b.toLowerCase()),
                  ))
                  .first
                  .toLowerCase(),
        title: t.title,
        dueAt: dateSortValue(
          start: t.start,
          due: t.due,
          isAllDay: t.isAllDay,
          today: today,
          view: rowView,
        ),
        createdAt: t.createdAtWall,
        modifiedAt: t.modifiedAtWall,
        sortOrder: taskOrderOf(t, input),
        listName: listNameOf(t),
      ),
  ];
  final rootById = {for (final t in roots) t.id: t};
  final sortedRoots = [
    for (final s in sortTasks(
      sortables,
      config.sort,
      descending: config.descending,
    ))
      rootById[s.id]!,
  ];
  final taskById = rootById;

  // 줄 만들기.
  int descendantsOf(String id, Set<String> seen) {
    var n = 0;
    for (final child in children[id] ?? const <MenuTaskRow>[]) {
      if (rootIds.contains(child.id) || !seen.add(child.id)) {
        continue;
      }
      n += 1 + descendantsOf(child.id, seen);
    }
    return n;
  }

  List<ViewRow> expand(
    MenuTaskRow t,
    String sectionKey, {
    required int depth,
    required Set<String> path,
  }) {
    final list = input.listById(t.listId);
    final count = descendantsOf(t.id, {t.id});
    final row = ViewRow(
      key: 'task:${t.id}@$sectionKey',
      task: t,
      depth: depth,
      childCount: count,
      collapsed: t.isCollapsed,
      dateLabel: taskDateLabel(
        start: t.start,
        due: t.due,
        isAllDay: t.isAllDay,
        today: today,
        texts: dateTexts,
        view: rowView,
      ),
      dateIsRelative: _dateIsRelative(
        start: t.start,
        due: t.due,
        isAllDay: t.isAllDay,
        today: today,
        view: rowView,
      ),
      listId: t.listId,
      listColor: list?.color,
      listName: list?.name ?? '',
    );
    final out = [row];
    if (target.smart == SpecialList.today && input.showChecklistItems) {
      for (final item in _todayChecklistItems(t, input, today)) {
        out.add(
          ViewRow(
            key: 'ci:${item.id}@$sectionKey',
            checklist: item,
            depth: depth + 1,
            dateLabel: taskDateLabel(
              start: item.start,
              isAllDay: item.isAllDay,
              today: today,
              texts: dateTexts,
              view: rowView,
            ),
            dateIsRelative: _dateIsRelative(
              start: item.start,
              isAllDay: item.isAllDay,
              today: today,
              view: rowView,
            ),
            listId: t.listId,
            listColor: list?.color,
            listName: list?.name ?? '',
          ),
        );
      }
    }
    if (!t.isCollapsed) {
      for (final child in children[t.id] ?? const <MenuTaskRow>[]) {
        if (rootIds.contains(child.id) || path.contains(child.id)) {
          continue;
        }
        out.addAll(
          expand(
            child,
            sectionKey,
            depth: depth + 1,
            path: {...path, child.id},
          ),
        );
      }
    }
    return out;
  }

  int collapsedCountOf(MenuTaskRow t) =>
      t.isCollapsed ? descendantsOf(t.id, {t.id}) : 0;

  final basis = _basisOf(config.group);
  final sections = <ViewSection>[];
  if (basis == null) {
    final rows = [
      for (final t in sortedRoots) ...expand(t, '', depth: 0, path: {t.id}),
    ];
    final count = sortedRoots.fold<int>(
      0,
      (sum, t) => sum + 1 + collapsedCountOf(t),
    );
    sections.add(ViewSection(header: null, rows: rows, count: count));
  } else {
    final items = [
      for (final t in sortedRoots)
        GroupItem(
          id: t.id,
          startAt: t.start,
          dueAt: t.due,
          isAllDay: t.isAllDay,
          createdAt: t.createdAtWall,
          tags: t.tags,
          priority: t.priority,
          listId: t.listId,
          listName: t.listId == input.inboxList?.id
              ? inboxName
              : (input.listById(t.listId)?.name ?? ''),
          collapsedChildCount: collapsedCountOf(t),
        ),
    ];
    final grouped = groupSections(
      items,
      basis,
      today: today,
      view: groupView,
      listOrder: _listOrder(input),
      descending: config.descending && config.sort == config.group,
    );
    for (final section in grouped) {
      final rows = <ViewRow>[
        for (final item in section.items)
          ...expand(
            taskById[item.id]!,
            section.header.key,
            depth: 0,
            path: {item.id},
          ),
      ];
      sections.add(
        ViewSection(header: section.header, rows: rows, count: section.count),
      );
    }
  }
  _attachOrphanChecklistItems(
    sections,
    input,
    target,
    today,
    dateTexts,
    rowView,
    rootIds,
    found,
  );
  return ListViewModel(
    settings: config,
    sections: sections,
    total: sortedRoots.length,
  );
}

/// 행 날짜 글자가 「오늘」·「내일」인가 (날짜가 없으면 아니다).
bool _dateIsRelative({
  DateTime? start,
  DateTime? due,
  required bool isAllDay,
  required DateTime today,
  required RowDateView view,
}) {
  final day = dateSortValue(
    start: start,
    due: due,
    isAllDay: isAllDay,
    today: today,
    view: view,
    followsRowDate: true,
  );
  return day != null && isTodayOrTomorrow(day, today: today);
}

bool _isRoot(
  MenuTaskRow t,
  Set<String> foundIds,
  Map<String, MenuTaskRow> byId,
) {
  final parent = t.parentId;
  return parent == null ||
      !foundIds.contains(parent) ||
      !byId.containsKey(parent);
}

/// 한 할 일의 실제 사용자 지정 순서 값: 그 목록 보기(`list:{listId}`)의 `sort_orders` 값이 있으면 그것, 없으면 `tasks.sort_order` (§4.10).
double taskOrderOf(MenuTaskRow t, MenuInputs input) => effectiveOrder(
  t.id,
  t.sortOrder,
  input.sortOrders[listViewKey(t.listId)] ?? const {},
);

/// 목록 그룹의 구간 순서: 기본함 → 일반 목록(`sort_order`·만든 순).
List<String> _listOrder(MenuInputs input) {
  final lists = input.lists.where((l) => !l.isClosed).toList()
    ..sort((a, b) {
      if (a.isInbox != b.isInbox) {
        return a.isInbox ? -1 : 1;
      }
      final bySort = a.sortOrder.compareTo(b.sortOrder);
      return bySort != 0 ? bySort : a.createdAt.compareTo(b.createdAt);
    });
  return [for (final l in lists) l.id];
}

/// 오늘 목록에 줄로 보이는, 부모 [task] 의 오늘 날짜 체크리스트 항목 (§5.11.2: 켜 둔 「하위 할 일 보이기」, 안 체크된 것, 오늘 날짜).
List<MenuChecklistRow> _todayChecklistItems(
  MenuTaskRow task,
  MenuInputs input,
  DateTime today,
) {
  final day = SmartDay(today);
  final items = [
    for (final item in input.checklistItems)
      if (item.taskId == task.id &&
          !item.deleted &&
          checklistItemInToday(
            itemDate: item.start,
            checked: item.isChecked,
            showSubtasks: input.showChecklistItems,
            day: day,
          ))
        item,
  ]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  return items;
}

/// 부모가 오늘 목록에 줄로 없는데 오늘 날짜인 체크리스트 항목은 맨 뒤 구간에 따로 더한다. (부모가 열린 미완료·보관 안 한 목록일 때만.)
void _attachOrphanChecklistItems(
  List<ViewSection> sections,
  MenuInputs input,
  MenuTarget target,
  DateTime today,
  RowDateTexts texts,
  RowDateView rowView,
  Set<String> rootIds,
  List<MenuTaskRow> found,
) {
  if (target.smart != SpecialList.today || !input.showChecklistItems) {
    return;
  }
  final shownParents = {for (final t in found) t.id};
  final orphans = <ViewRow>[];
  for (final parent in input.tasks) {
    if (shownParents.contains(parent.id) ||
        parent.deletedAt != null ||
        parent.status != 0) {
      continue;
    }
    final list = input.listById(parent.listId);
    if (list == null || list.isClosed) {
      continue;
    }
    for (final item in _todayChecklistItems(parent, input, today)) {
      orphans.add(
        ViewRow(
          key: 'ci:${item.id}@orphan',
          checklist: item,
          depth: 0,
          dateLabel: taskDateLabel(
            start: item.start,
            isAllDay: item.isAllDay,
            today: today,
            texts: texts,
            view: rowView,
          ),
          dateIsRelative: _dateIsRelative(
            start: item.start,
            isAllDay: item.isAllDay,
            today: today,
            view: rowView,
          ),
          listId: parent.listId,
          listColor: list.color,
          listName: list.name,
        ),
      );
    }
  }
  if (orphans.isEmpty) {
    return;
  }
  if (sections.isEmpty) {
    sections.add(
      ViewSection(header: null, rows: orphans, count: orphans.length),
    );
  } else {
    final last = sections.removeLast();
    sections.add(
      ViewSection(
        header: last.header,
        rows: [...last.rows, ...orphans],
        count: last.count + orphans.length,
      ),
    );
  }
}
