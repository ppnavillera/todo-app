/// 정렬·그룹 선택지와 방향·저장 문자열 (spec §5.11.9, Q86, Q95 (2)(3)(6), 4A-2 계약 K2·K3·H-c).
///
/// 칩의 글자는 화면 쪽(`screen_strings.dart`)에 있고, 여기서는 칩이 가리키는 기준(`SortKey`)·순서·방향·저장 문자열만 정한다.
library;

import '../policies/policies.dart';
import 'sort_group.dart';

/// 정렬·그룹을 고르는 보기의 종류. 선택지가 다르다.
enum SortViewKind {
  /// 일반 목록(`lists` 행이 있는 보기): 그룹 6개·정렬 7개 [확인: 원본 화면] (`09b-sort-panel`).
  list,

  /// 오늘·전체·내일·다음 7일: 기본 묶음 [확인] (spec §5.11.9). 생성·수정 시각은 앱 설정에 따라 더해진다.
  special,

  /// 태그·폴더 보기: 특수 보기와 같은 선택지로 둔다 [추정] (Q95 (3), K2 (c)).
  tagOrFolder,
}

/// 일반 목록의 그룹 칩 6개, 화면 순서대로: 사용자 설정·날짜·작성 날짜·태그·우선 순위·없음 [확인: 원본 화면].
const List<SortKey> listGroupChoices = [
  SortKey.customOrder,
  SortKey.dueDate,
  SortKey.createdAt,
  SortKey.tag,
  SortKey.priority,
  SortKey.none,
];

/// 일반 목록의 정렬 칩 7개, 화면 순서대로: 사용자 설정·날짜·작성 날짜·수정된 날짜·제목·태그·우선 순위 [확인: 원본 화면].
const List<SortKey> listSortChoices = [
  SortKey.customOrder,
  SortKey.dueDate,
  SortKey.createdAt,
  SortKey.modifiedAt,
  SortKey.title,
  SortKey.tag,
  SortKey.priority,
];

/// 방향(오름·내림)이 있는 정렬 칩 — 우선 순위·날짜·제목 세 개뿐이다 [확인: 원본 문자열 `sort_rule_ascending/descending_priority·time·title`]
/// (4A-2 계약 K3·H-c). 원본 문자열 `time` 은 칩 「날짜」로 본다. 같은 칩을 다시 눌러 방향을 바꾸는 조작은 (새로 정함, Q86) 상수 없이 이 모듈 규칙이다.
const Set<SortKey> sortDirectionChoiceKeys = {SortKey.priority, SortKey.dueDate, SortKey.title};

/// [kind] 보기의 그룹 칩 (화면 순서).
List<SortKey> groupChoicesFor(
  SortViewKind kind, {
  bool creationModifiedEnabled = creationModifiedTimeChoicesEnabled,
}) => kind == SortViewKind.list
    ? listGroupChoices
    : smartListGroupChoices(creationModifiedEnabled: creationModifiedEnabled);

/// [kind] 보기의 정렬 칩 (화면 순서). 특수·태그·폴더 보기는 우선 순위·태그·제목(사전순)·날짜 [확인].
List<SortKey> sortChoicesFor(
  SortViewKind kind, {
  bool creationModifiedEnabled = creationModifiedTimeChoicesEnabled,
}) => kind == SortViewKind.list
    ? listSortChoices
    : smartListSortChoices(creationModifiedEnabled: creationModifiedEnabled);

/// 이 정렬 칩에 방향 표시·다시 누르기 조작이 있는가 (K3). 그룹 칩에는 방향이 없다.
bool sortChipHasDirection(SortKey key) => sortDirectionChoiceKeys.contains(key);

/// 정렬 선택: 기준과 방향.
class SortSelection {
  const SortSelection(this.key, {required this.descending});

  /// 기준 [key] 의 기본 방향(우선 순위 내림, 날짜·제목 오름, 그 밖은 오름)으로 만든 선택.
  factory SortSelection.defaultFor(SortKey key) => SortSelection(key, descending: defaultDescending(key));

  final SortKey key;
  final bool descending;

  @override
  bool operator ==(Object other) => other is SortSelection && other.key == key && other.descending == descending;

  @override
  int get hashCode => Object.hash(key, descending);

  @override
  String toString() => 'SortSelection(${key.name}, ${descending ? 'desc' : 'asc'})';
}

/// 정렬 칩 [tapped] 를 눌렀을 때의 새 선택.
/// - 이미 고른 칩이고 방향이 있는 칩(우선 순위·날짜·제목)이면 방향만 뒤집는다 (K3, 새로 정함).
/// - 방향이 없는 칩(작성 날짜·수정된 날짜·태그·사용자 설정)을 다시 눌러도 바뀌지 않는다 (기본 방향으로 고정).
/// - 다른 칩으로 옮기면 그 칩의 기본 방향으로 저장한다.
SortSelection selectSortChip(SortSelection current, SortKey tapped) {
  if (tapped != current.key) {
    return SortSelection.defaultFor(tapped);
  }
  if (sortChipHasDirection(tapped)) {
    return SortSelection(tapped, descending: !current.descending);
  }
  return SortSelection.defaultFor(tapped);
}

// ── 저장 문자열 (Q95 (6), 4A-2 계약 N4) ───────────────────────────────

/// 기준 → `lists.sort_by`·`group_by` 와 `listView.views.*.sortBy·groupBy` 에 저장하는 글자.
String storedValueOf(SortKey key) => sortGroupStoredValues[key.name] ?? key.name;

/// 방향 → `asc`·`desc`.
String storedDirectionOf({required bool descending}) =>
    sortGroupStoredValues[descending ? 'descending' : 'ascending']!;

/// 저장된 글자 → 기준. 모르는 글자·비어 있음은 [fallback] (예: 정렬은 사용자 설정, 그룹은 없음).
SortKey sortKeyFromStored(String? value, {required SortKey fallback}) {
  if (value == null) {
    return fallback;
  }
  for (final entry in sortGroupStoredValues.entries) {
    if (entry.value != value) {
      continue;
    }
    for (final key in SortKey.values) {
      if (key.name == entry.key) {
        return key;
      }
    }
  }
  return fallback;
}

/// 저장된 방향 글자 → 내림 여부. 모르는 글자는 [fallback] (그 기준의 기본 방향).
bool descendingFromStored(String? value, {required bool fallback}) {
  if (value == sortGroupStoredValues['descending']) {
    return true;
  }
  if (value == sortGroupStoredValues['ascending']) {
    return false;
  }
  return fallback;
}

/// 특수·태그·폴더 보기(키 `today`·`all`·`tomorrow`·`week`·`tag`·`group`)의 기본 정렬·그룹 [추정] (Q95 (3)).
({SortSelection sort, SortKey group}) specialViewDefaultsOf(String viewKind) {
  final d = specialViewDefaults[viewKind] ?? specialViewDefaults['today']!;
  final sort = sortKeyFromStored(d['sortBy'], fallback: SortKey.priority);
  return (sort: SortSelection.defaultFor(sort), group: sortKeyFromStored(d['groupBy'], fallback: SortKey.none));
}
