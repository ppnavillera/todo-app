/// 슬라이드 메뉴의 줄·개수·고정 — spec.md §5.11.12 [확인], 4A-1 계약 단계 3. 순수 Dart (Flutter·저장소를 가져오지 않는다).
///
/// 화면은 저장소에서 읽은 행을 이 파일의 행 값으로 바꿔 [buildMenu] 에 넘기고, 돌려받은 줄을 그대로 그린다.
/// 날짜는 벽시계 값(`DateTime.utc(...)`) 이고 「오늘 0시」는 호출하는 쪽이 정해 넘긴다 (`smart_lists.dart`).
library;

import '../policies/policies.dart';
import 'list_kind.dart';
import 'menu.dart';
import 'smart_lists.dart';

/// 메뉴에서 고르는 것. 같은 값이면 같다 ([key] 로 비교한다).
class MenuTarget {
  const MenuTarget._(this.key, {this.smart, this.id});

  /// 특수 목록 (전체·오늘·내일·다음 7일).
  factory MenuTarget.smart(SpecialList list) => MenuTarget._('smart:${list.stringId}', smart: list);

  /// 기본함.
  static const MenuTarget inbox = MenuTarget._('inbox');

  /// 일반 목록 (기본함은 [inbox]).
  factory MenuTarget.list(String id) => MenuTarget._('list:$id', id: id);

  /// 폴더(목록 그룹).
  factory MenuTarget.group(String id) => MenuTarget._('group:$id', id: id);

  /// 태그 (이름으로 가리킨다, spec §7.5 고정 항목의 `tag` id).
  factory MenuTarget.tag(String name) => MenuTarget._('tag:$name', id: name);

  final String key;
  final SpecialList? smart;

  /// 목록·폴더 ID 또는 태그 이름.
  final String? id;

  bool get isSmart => smart != null;
  bool get isList => key.startsWith('list:');
  bool get isGroup => key.startsWith('group:');
  bool get isTag => key.startsWith('tag:');

  @override
  bool operator ==(Object other) => other is MenuTarget && other.key == key;

  @override
  int get hashCode => key.hashCode;

  @override
  String toString() => key;
}

/// 메뉴에 나오는 특수 목록: [smartListMenuOrder] 의 문자열 ID 가 가리키는 것 (전체·오늘·내일·다음 7일).
const List<SpecialList> menuSmartLists = [SpecialList.all, SpecialList.today, SpecialList.tomorrow, SpecialList.week];

class MenuListRow {
  const MenuListRow({
    required this.id,
    required this.name,
    this.groupId,
    this.isInbox = false,
    this.isClosed = false,
    this.smartListMode = 1,
    this.sortOrder = 0,
    this.createdAt = '',
    this.color,
    this.groupBy,
    this.sortBy,
    this.sortDir,
  });

  final String id;
  final String name;
  final String? groupId;
  final bool isInbox;
  final bool isClosed;
  final int smartListMode;
  final double sortOrder;
  final String createdAt;

  /// `lists.color` (hex 글자 또는 없음). 행 왼쪽 색 띠에 쓴다.
  final String? color;

  /// `lists.group_by`·`sort_by`·`sort_dir` 의 저장 글자 (`sort_choices.dart` 의 [storedValueOf] 꼴).
  final String? groupBy;
  final String? sortBy;
  final String? sortDir;
}

class MenuGroupRow {
  const MenuGroupRow({required this.id, required this.name, this.sortOrder = 0, this.createdAt = ''});

  final String id;
  final String name;
  final double sortOrder;
  final String createdAt;
}

class MenuTagRow {
  const MenuTagRow({required this.id, required this.name, this.sortOrder = 0, this.createdAt = ''});

  final String id;
  final String name;
  final double sortOrder;
  final String createdAt;
}

/// 저장된 고정 한 줄 (`pins`, 00 §2.2). [type] 은 `list`·`listGroup`·`tag`·`smartList` 만 (spec §7.5).
class MenuPinRow {
  const MenuPinRow({required this.type, required this.refId, this.position = 0});

  final String type;
  final String refId;
  final int position;
}

/// 메뉴가 세는 할 일 한 줄. 화면이 저장소 행에서 만든다.
class MenuTaskRow {
  const MenuTaskRow({
    required this.id,
    required this.listId,
    this.title = '',
    this.parentId,
    this.isNote = false,
    this.status = 0,
    this.deletedAt,
    this.tags = const [],
    this.start,
    this.due,
    this.sortOrder = 0,
    this.createdAt = '',
    this.modifiedAt = '',
    this.createdAtWall,
    this.modifiedAtWall,
    this.priority = 0,
    this.isAllDay = false,
    this.hasContent = false,
    this.isCollapsed = false,
    this.hasRepeat = false,
    this.repeatMark = false,
    this.hasReminder = false,
    this.completedAtWall,
    this.pinned = false,
    this.completing = false,
    this.isChecklist = false,
    this.progress = 0,
  });

  final String id;
  final String listId;
  final String title;
  final String? parentId;
  final bool isNote;

  /// 0 미완료, 2 완료, −1 포기 (`smart_lists.dart` 와 같다).
  final int status;
  final DateTime? deletedAt;
  final List<String> tags;
  final DateTime? start;
  final DateTime? due;
  final double sortOrder;
  final String createdAt;

  /// `tasks.updated_at` (정렬 「수정된 날짜」).
  final String modifiedAt;

  /// 만든·고친 시각을 앱 시간대의 벽시계 값으로 바꾼 것 (작성 날짜 그룹·정렬에 쓴다). 읽지 못하면 null.
  final DateTime? createdAtWall;
  final DateTime? modifiedAtWall;

  /// 0·1·3·5 (spec §4.5).
  final int priority;
  final bool isAllDay;

  /// 본문(`tasks.content`)이 있는가 (행의 본문 아이콘).
  final bool hasContent;

  /// 하위 할 일을 접어 두었는가 (`tasks.is_collapsed`, spec §4.5).
  final bool isCollapsed;

  /// 반복 규칙이 있는가 (체크 상자는 6단계까지 비활성).
  final bool hasRepeat;

  /// 줄에 반복 그림을 보이는가 (`showsRepeatMark`).
  final bool repeatMark;

  /// 앞으로 울릴 알림이 있는가 (줄의 ⏰, 캡처 `46`·`34`).
  final bool hasReminder;

  /// 닫은(완료·포기) 시각(`tasks.completed_at`)을 앱 시간대의 벽시계 값으로 바꾼 것. 완료 칸의 정렬과 「오늘 닫힌 것」 판정에 쓴다. 없으면 null.
  final DateTime? completedAtWall;

  /// 상단 고정했는가 (`tasks.pinned_at`, 밀기 단추의 글을 정한다).
  final bool pinned;

  /// 방금 체크해 완료됐지만 150ms 동안은 목록에 그대로 두는 줄 (§5.11.6): 완료 모양으로 그린다. [heldCompleting] 이 만든다.
  final bool completing;

  /// 체크리스트 할 일인가(`tasks.kind`)와 그 진행률 0~100(`tasks.progress`). 줄의 상자 모양과 진행률 원 (A95).
  final bool isChecklist;
  final int progress;

  /// 이 줄을 미완료 줄로 되돌려 150ms 동안 목록에 그대로 두는 복사본 (완료 모양으로 그린다, §5.11.6).
  MenuTaskRow heldCompleting() => MenuTaskRow(
    id: id,
    listId: listId,
    title: title,
    parentId: parentId,
    isNote: isNote,
    status: 0,
    deletedAt: deletedAt,
    tags: tags,
    start: start,
    due: due,
    sortOrder: sortOrder,
    createdAt: createdAt,
    modifiedAt: modifiedAt,
    createdAtWall: createdAtWall,
    modifiedAtWall: modifiedAtWall,
    priority: priority,
    isAllDay: isAllDay,
    hasContent: hasContent,
    isCollapsed: isCollapsed,
    hasRepeat: hasRepeat,
    repeatMark: repeatMark,
    hasReminder: hasReminder,
    completedAtWall: completedAtWall,
    pinned: pinned,
    completing: true,
    isChecklist: isChecklist,
    progress: progress,
  );
}

/// 체크리스트 항목 한 줄 (`checklist_items`, spec §4.6). 오늘 목록에 오늘 날짜의 항목이 행으로 보인다 (§5.11.2).
class MenuChecklistRow {
  const MenuChecklistRow({
    required this.id,
    required this.taskId,
    this.title = '',
    this.isChecked = false,
    this.start,
    this.isAllDay = false,
    this.sortOrder = 0,
    this.deleted = false,
  });

  final String id;
  final String taskId;
  final String title;
  final bool isChecked;
  final DateTime? start;
  final bool isAllDay;
  final double sortOrder;
  final bool deleted;
}

/// [buildMenu] 와 [tasksOfTarget] 의 입력.
class MenuInputs {
  const MenuInputs({
    required this.lists,
    this.groups = const [],
    this.tags = const [],
    this.pins = const [],
    this.visibility = const {},
    this.tasks = const [],
    this.checklistItems = const [],
    this.sortOrders = const {},
    this.viewSettings = const {},
    this.showChecklistItems = false,
    this.showCompleted = defaultShowCompleted,
    required this.today,
    this.me = '',
  });

  final List<MenuListRow> lists;
  final List<MenuGroupRow> groups;
  final List<MenuTagRow> tags;
  final List<MenuPinRow> pins;

  /// `user_settings.data.smartListVisibility` 의 값(`all`·`today`·`tomorrow`·`week`·`tags` → `show`/`hide`/`auto`). 없는 키는 보이기.
  final Map<String, String> visibility;
  final List<MenuTaskRow> tasks;
  final List<MenuChecklistRow> checklistItems;

  /// 보기별 사용자 지정 순서 값 (`sort_orders`): 보기 키(`list:{id}`) → 할 일 ID → 값. 이 값이 있으면 `tasks.sort_order` 를 이긴다 (§4.10).
  final Map<String, Map<String, double>> sortOrders;

  /// `user_settings.data.listView.views.{보기 키}` 의 `groupBy`·`sortBy`·`sortDir` (일반 목록이 아닌 보기, K1).
  final Map<String, Map<String, String>> viewSettings;

  /// 오늘 목록에 오늘 날짜의 체크리스트 항목 행을 넣는가 (「하위 할 일 보이기」, Q87).
  final bool showChecklistItems;

  /// `user_settings.data.showCompleted` — 완료한 할 일을 보이는가 (⋮ 「완료된 할일 숨기기」, Q87). 키가 없으면 [defaultShowCompleted].
  final bool showCompleted;

  /// 앱 시간대의 오늘 0시 (벽시계).
  final DateTime today;
  final String me;

  SmartVisibility visibilityOf(String key) => parseSmartVisibility(visibility[key]);

  MenuListRow? get inboxList {
    for (final l in lists) {
      if (l.isInbox) {
        return l;
      }
    }
    return null;
  }

  MenuListRow? listById(String id) {
    for (final l in lists) {
      if (l.id == id) {
        return l;
      }
    }
    return null;
  }
}

/// 메뉴 한 줄.
class MenuLine {
  const MenuLine({required this.target, required this.name, required this.count, this.pinned = false});

  final MenuTarget target;
  final String name;

  /// 미완료 개수 (하위 할 일·노트 포함, 완료·삭제 제외).
  final int count;

  /// 고정 영역의 줄인가.
  final bool pinned;
}

/// 폴더(그룹)와 그 안의 목록, 또는 그룹이 아닌 목록 하나 ([children] 비어 있음).
class MenuNode {
  const MenuNode({required this.line, this.children = const [], this.isGroup = false});

  final MenuLine line;
  final List<MenuLine> children;
  final bool isGroup;
}

/// [buildMenu] 의 결과. 그리는 순서는 [menuSections] 가 정한다.
class MenuTree {
  const MenuTree({
    required this.pinned,
    required this.smart,
    required this.inbox,
    required this.showTags,
    required this.tags,
    required this.tagsCount,
    required this.lists,
    required this.divider,
  });

  final List<MenuLine> pinned;
  final List<MenuLine> smart;
  final MenuLine? inbox;

  /// 태그 줄을 그리는가 (태그 목록이 숨김이 아닐 때).
  final bool showTags;
  final List<MenuLine> tags;
  final int tagsCount;
  final List<MenuNode> lists;

  /// 일반 목록이 5개 이상이라 목록 앞에 구분선을 그린다.
  final bool divider;
}

/// 메뉴 대상의 이름. 특수 목록의 이름은 [smartNames] 에서 가져온다.
String menuTargetName(MenuTarget t, MenuInputs input, Map<SpecialList, String> smartNames, String inboxName) {
  if (t.isSmart) {
    return smartNames[t.smart] ?? '';
  }
  if (t == MenuTarget.inbox) {
    return inboxName;
  }
  if (t.isList) {
    return input.listById(t.id!)?.name ?? '';
  }
  if (t.isGroup) {
    for (final g in input.groups) {
      if (g.id == t.id) {
        return g.name;
      }
    }
    return '';
  }
  return t.id ?? '';
}

SmartTask _smartOf(MenuTaskRow t, MenuInputs input) {
  final list = input.listById(t.listId);
  return SmartTask(
    id: t.id,
    start: t.start,
    due: t.due,
    isNote: t.isNote,
    status: t.status,
    deletedAt: t.deletedAt,
    ownerId: input.me,
    listClosed: list?.isClosed ?? false,
    smartListMode: list?.smartListMode,
  );
}

bool _openAndKept(MenuTaskRow t) => t.deletedAt == null && t.status == 0;

int _compareTasks(MenuTaskRow a, MenuTaskRow b) {
  final bySort = a.sortOrder.compareTo(b.sortOrder);
  if (bySort != 0) {
    return bySort;
  }
  final byCreated = a.createdAt.compareTo(b.createdAt);
  return byCreated != 0 ? byCreated : a.id.compareTo(b.id);
}

/// 그 줄을 열면 보이는 미완료 할 일 (평평하게, `sort_order`·생성 순). 하위 할 일·노트를 포함하고 완료·삭제는 뺀다.
/// 특수 목록은 §5.11.2 조건, 일반 목록·기본함은 그 목록, 폴더는 그 안의 (보관하지 않은) 목록, 태그는 그 태그가 붙은 것.
/// 숨김 설정으로 기본 목록 내용을 보이는 처리는 [effectiveTarget] 이 한다.
List<MenuTaskRow> tasksOfTarget(MenuTarget target, MenuInputs input) {
  final day = SmartDay(input.today);
  final found = <MenuTaskRow>[];
  switch (target) {
    case MenuTarget(:final smart?):
      for (final t in input.tasks) {
        final s = _smartOf(t, input);
        final inside = switch (smart) {
          SpecialList.all => inAll(s, me: input.me),
          SpecialList.today => inToday(s, day, me: input.me),
          SpecialList.tomorrow => inTomorrow(s, day, me: input.me),
          SpecialList.week => inWeek(s, day, me: input.me),
          _ => false,
        };
        if (inside) {
          found.add(t);
        }
      }
    case MenuTarget.inbox:
      final inbox = input.inboxList;
      if (inbox != null) {
        found.addAll(input.tasks.where((t) => t.listId == inbox.id && _openAndKept(t)));
      }
    default:
      if (target.isList) {
        found.addAll(input.tasks.where((t) => t.listId == target.id && _openAndKept(t)));
      } else if (target.isGroup) {
        final ids = {
          for (final l in input.lists)
            if (l.groupId == target.id && !l.isClosed) l.id,
        };
        found.addAll(input.tasks.where((t) => ids.contains(t.listId) && _openAndKept(t)));
      } else if (target.isTag) {
        for (final t in input.tasks) {
          if (_openAndKept(t) && t.tags.contains(target.id) && !(input.listById(t.listId)?.isClosed ?? false)) {
            found.add(t);
          }
        }
      }
  }
  found.sort(_compareTasks);
  return found;
}

/// 실제로 보여 줄 대상. 전체·오늘·내일·다음 7일이 숨기기이거나 「자동이고 비었으면」 기본함 내용을 보인다 (§5.11.12). 예정·태그 줄은 그대로.
MenuTarget effectiveTarget(MenuTarget target, MenuInputs input) {
  final smart = target.smart;
  if (smart == null || smart.stringId == null) {
    return target;
  }
  final visibility = input.visibilityOf(smart.stringId!);
  final isEmpty = visibility == SmartVisibility.auto && tasksOfTarget(target, input).isEmpty;
  return showDefaultListContent(smart, visibility, isEmpty: isEmpty) ? MenuTarget.inbox : target;
}

/// 저장된 고정 한 줄이 가리키는 대상. 알 수 없는 유형·특수 목록이면 null.
MenuTarget? pinTarget(MenuPinRow pin, MenuInputs input) {
  switch (pin.type) {
    case 'smartList':
      final list = SpecialList.fromString(pin.refId);
      return list != null && menuSmartLists.contains(list) ? MenuTarget.smart(list) : null;
    case 'list':
      final list = input.listById(pin.refId);
      if (list == null || list.isClosed) {
        return null;
      }
      return list.isInbox ? MenuTarget.inbox : MenuTarget.list(list.id);
    case 'listGroup':
      return input.groups.any((g) => g.id == pin.refId) ? MenuTarget.group(pin.refId) : null;
    case 'tag':
      return input.tags.any((t) => t.name == pin.refId) ? MenuTarget.tag(pin.refId) : null;
  }
  return null;
}

/// 고정 항목 순서: 저장된 순서(`position`)를 따르고, 저장 목록에 없는(지운 목록·태그) 항목은 뺀다. 같은 대상이 둘이면 앞의 것만 둔다 (§5.11.12 [확인]).
List<MenuTarget> pinnedTargets(MenuInputs input) {
  final indexed = [for (var i = 0; i < input.pins.length; i++) (i, input.pins[i])]
    ..sort((a, b) {
      final byPosition = a.$2.position.compareTo(b.$2.position);
      return byPosition != 0 ? byPosition : a.$1.compareTo(b.$1);
    });
  final seen = <MenuTarget>{};
  final result = <MenuTarget>[];
  for (final (_, pin) in indexed) {
    final target = pinTarget(pin, input);
    if (target != null && seen.add(target)) {
      result.add(target);
    }
  }
  return result;
}

/// 고정 저장(R13)에 보낼 `{type, id}` — 고정 대상 → 서버 유형. 고정할 수 없는 대상이면 null.
({String type, String id})? pinItemOf(MenuTarget target, MenuInputs input) {
  if (target.isSmart) {
    final id = target.smart!.stringId;
    return id == null ? null : (type: 'smartList', id: id);
  }
  if (target == MenuTarget.inbox) {
    final inbox = input.inboxList;
    return inbox == null ? null : (type: 'list', id: inbox.id);
  }
  if (target.isList) {
    return (type: 'list', id: target.id!);
  }
  if (target.isGroup) {
    return (type: 'listGroup', id: target.id!);
  }
  if (target.isTag) {
    return (type: 'tag', id: target.id!);
  }
  return null;
}

/// 고정하거나 푼 뒤의 고정 순서: 이미 고정돼 있으면 빼고(「고정 취소」), 아니면 맨 뒤에 더한다(「고정됨」). 다른 항목의 순서는 그대로다.
List<MenuTarget> toggledPins(MenuTarget target, MenuInputs input) {
  final current = pinnedTargets(input);
  return current.contains(target) ? [for (final t in current) if (t != target) t] : [...current, target];
}

/// 메뉴를 만든다. 고정한 항목은 고정 영역으로 옮겨 가고 원래 자리에는 나오지 않는다 (같은 이름의 줄이 둘 생기지 않게, 새로 정함).
MenuTree buildMenu(
  MenuInputs input, {
  required Map<SpecialList, String> smartNames,
  required String inboxName,
  List<String>? order,
}) {
  int count(MenuTarget t) => tasksOfTarget(t, input).length;
  MenuLine line(MenuTarget t, {bool pinned = false}) =>
      MenuLine(target: t, name: menuTargetName(t, input, smartNames, inboxName), count: count(t), pinned: pinned);

  final pins = pinnedTargets(input);
  final pinnedSet = pins.toSet();

  final smart = <MenuLine>[
    for (final id in smartListMenuOrder)
      if (SpecialList.fromString(id) case final list? when menuSmartLists.contains(list))
        if (input.visibilityOf(id) != SmartVisibility.hide && !pinnedSet.contains(MenuTarget.smart(list))) line(MenuTarget.smart(list)),
  ];

  final inbox = input.inboxList;
  final inboxLine = inbox == null || pinnedSet.contains(MenuTarget.inbox) ? null : line(MenuTarget.inbox);

  final tagsHidden = input.visibilityOf('tags') == SmartVisibility.hide;
  final tags = [
    for (final t in input.tags.toList()..sort((a, b) => _byOrder(a.sortOrder, a.createdAt, a.name, b.sortOrder, b.createdAt, b.name)))
      if (!pinnedSet.contains(MenuTarget.tag(t.name))) line(MenuTarget.tag(t.name)),
  ];
  final tagsCount = {
    for (final t in input.tags) ...tasksOfTarget(MenuTarget.tag(t.name), input).map((e) => e.id),
  }.length;

  // 일반 목록과 폴더를 `sort_order` 순으로 섞어 놓는다. 보관한 목록은 메뉴에 없다.
  final general = input.lists.where((l) => !l.isInbox && !l.isClosed).toList();
  final groupIds = {for (final g in input.groups) g.id};
  final standalone = general.where((l) => l.groupId == null || !groupIds.contains(l.groupId)).toList();
  final nodes = <({double sort, String created, String key, MenuNode node})>[];
  for (final l in standalone) {
    final target = MenuTarget.list(l.id);
    if (pinnedSet.contains(target)) {
      continue;
    }
    nodes.add((sort: l.sortOrder, created: l.createdAt, key: l.id, node: MenuNode(line: line(target))));
  }
  for (final g in input.groups) {
    final target = MenuTarget.group(g.id);
    final inside = general.where((l) => l.groupId == g.id).toList()
      ..sort((a, b) => _byOrder(a.sortOrder, a.createdAt, a.id, b.sortOrder, b.createdAt, b.id));
    final children = [
      for (final l in inside)
        if (!pinnedSet.contains(MenuTarget.list(l.id))) line(MenuTarget.list(l.id)),
    ];
    if (pinnedSet.contains(target)) {
      continue;
    }
    nodes.add((sort: g.sortOrder, created: g.createdAt, key: g.id, node: MenuNode(line: line(target), children: children, isGroup: true)));
  }
  nodes.sort((a, b) => _byOrder(a.sort, a.created, a.key, b.sort, b.created, b.key));

  final divider = showListDivider([
    for (var i = 0; i < standalone.length; i++) const MenuList(),
    for (final g in input.groups) MenuList.group(general.where((l) => l.groupId == g.id).length),
  ]);

  return MenuTree(
    pinned: [for (final t in pins) line(t, pinned: true)],
    smart: smart,
    inbox: inboxLine,
    showTags: !tagsHidden,
    tags: tags,
    tagsCount: tagsCount,
    lists: [for (final n in nodes) n.node],
    divider: divider,
  );
}

int _byOrder(double sortA, String createdA, String keyA, double sortB, String createdB, String keyB) {
  final bySort = sortA.compareTo(sortB);
  if (bySort != 0) {
    return bySort;
  }
  final byCreated = createdA.compareTo(createdB);
  return byCreated != 0 ? byCreated : keyA.compareTo(keyB);
}
