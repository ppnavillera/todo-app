/// 정렬·그룹 — spec.md §5.11.9 [확인] + Q41(기본 방향·값 없는 항목·사전순, 새로 정함, 임시)·Q45(생성·수정 시각 설정, 새로 정함, 임시).
///
/// 확정된 것은 「우선순위는 큰 값이 앞」과 「고른 기준 하나 + 같으면 사용자 지정 순서」뿐이다. 그룹 구간 나누기·구간 이름은 만들지 않는다 (Q41).
library;

import '../policies/policies.dart';

/// 정렬·그룹 기준 값 (MVP 해당분).
enum SortKey {
  customOrder,
  dueDate,
  startDate,
  priority,
  tag,
  list,
  createdAt,
  modifiedAt,
  completedAt,
  progress,
  title,
  none,
}

/// 스마트 목록 등(일반 목록·목록 그룹 밖)에서 고를 수 있는 기본 묶음 [확인]. 그룹 = 없음·우선순위·태그·마감일·목록,
/// 정렬 = 우선순위·태그·사전순·마감일. 생성·수정 시각은 앱 설정에 따라 두 묶음에 더해진다 [확인] — 설정 기본값은 [미확인]
/// (`creationModifiedTimeChoicesEnabled`, Q45). 사용자 지정 순서·진행률·할 일 날짜·완료 시각은 이 기본 묶음에 없다.
List<SortKey> smartListGroupChoices({
  bool creationModifiedEnabled = creationModifiedTimeChoicesEnabled,
}) => [
  SortKey.none,
  SortKey.priority,
  SortKey.tag,
  SortKey.dueDate,
  SortKey.list,
  if (creationModifiedEnabled) ...[SortKey.createdAt, SortKey.modifiedAt],
];

List<SortKey> smartListSortChoices({
  bool creationModifiedEnabled = creationModifiedTimeChoicesEnabled,
}) => [
  SortKey.priority,
  SortKey.tag,
  SortKey.title,
  SortKey.dueDate,
  if (creationModifiedEnabled) ...[SortKey.createdAt, SortKey.modifiedAt],
];

/// 새 목록의 기본 정렬·그룹: 정렬 = 사용자 지정 순서, 그룹 = 없음 (`defaultSortIsCustomOrder`, `defaultGroupIsNone`).
({SortKey sort, SortKey group}) newListDefaults() => (
  sort: defaultSortIsCustomOrder ? SortKey.customOrder : SortKey.none,
  group: defaultGroupIsNone ? SortKey.none : SortKey.priority,
);

/// 정렬에 쓰는 할 일의 값.
class SortableTask {
  const SortableTask({
    required this.id,
    this.priority = 0,
    this.tag,
    this.title = '',
    this.dueAt,
    this.startAt,
    this.createdAt,
    this.modifiedAt,
    this.completedAt,
    this.progress,
    this.sortOrder = 0,
    this.listName,
  });

  final String id;
  final int priority;
  final String? tag;
  final String title;
  final DateTime? dueAt;
  final DateTime? startAt;
  final DateTime? createdAt;
  final DateTime? modifiedAt;
  final DateTime? completedAt;
  final int? progress;

  /// 사용자 지정 순서 값 (작을수록 앞).
  final double sortOrder;
  final String? listName;
}

Comparable<Object>? _valueOf(SortableTask t, SortKey key) => switch (key) {
  SortKey.priority => t.priority,
  SortKey.tag => t.tag,
  SortKey.title => sortTitleCaseInsensitive ? t.title.toLowerCase() : t.title,
  SortKey.dueDate => t.dueAt,
  SortKey.startDate => t.startAt,
  SortKey.createdAt => t.createdAt,
  SortKey.modifiedAt => t.modifiedAt,
  SortKey.completedAt => t.completedAt,
  SortKey.progress => t.progress,
  SortKey.list => t.listName,
  SortKey.customOrder => t.sortOrder,
  SortKey.none => null,
};

/// 기준 [key] 의 기본 방향이 내림(큰 값이 앞)인가. 우선순위는 큰 값이 앞 [확인], 나머지는 오름 (Q41 임시).
bool defaultDescending(
  SortKey key, {
  Set<String> descendingKeys = sortDescendingKeys,
}) => descendingKeys.contains(key.name);

/// 고른 기준 하나로 정렬하고, 같으면 사용자 지정 순서로 가른다. 값이 없는 항목(날짜 없음 등)은 방향과 관계없이 맨 뒤다 (Q41 임시).
/// [descending] 을 안 주면 기준의 기본 방향. 원래 순서는 건드리지 않고 새 목록을 돌려준다.
List<SortableTask> sortTasks(
  Iterable<SortableTask> tasks,
  SortKey key, {
  bool? descending,
  bool missingLast = sortMissingValuesLast,
  Set<String> descendingKeys = sortDescendingKeys,
}) {
  final desc =
      descending ?? defaultDescending(key, descendingKeys: descendingKeys);
  int byCustomOrder(SortableTask a, SortableTask b) =>
      a.sortOrder.compareTo(b.sortOrder);
  int compare(SortableTask a, SortableTask b) {
    if (key == SortKey.none || key == SortKey.customOrder) {
      return byCustomOrder(a, b);
    }
    final va = _valueOf(a, key);
    final vb = _valueOf(b, key);
    if (va == null && vb == null) return byCustomOrder(a, b);
    if (va == null) return missingLast ? 1 : -1;
    if (vb == null) return missingLast ? -1 : 1;
    final c = va.compareTo(vb);
    if (c == 0) return byCustomOrder(a, b);
    return desc ? -c : c;
  }

  final list = tasks.toList();
  // 안정 정렬 (같은 값은 입력 순서 유지).
  final indexed = [for (var i = 0; i < list.length; i++) (i, list[i])];
  indexed.sort((x, y) {
    final c = compare(x.$2, y.$2);
    return c != 0 ? c : x.$1.compareTo(y.$1);
  });
  return [for (final e in indexed) e.$2];
}
