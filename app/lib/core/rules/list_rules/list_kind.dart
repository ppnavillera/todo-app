/// 목록 판정 — spec.md §5.11.1·§5.11.2·§5.11.11 [확인].
library;

import '../policies/policies.dart';

/// 특수 목록: 숫자 ID 와 문자열 ID 를 한 쌍씩 가진다. MVP API 는 문자열 ID 만 쓴다 (새로 정함).
enum SpecialList {
  all(-1, 'all'),
  today(-10001, 'today'),
  week(-10002, 'week'),
  completed(-10003, 'completed'),
  tags(-10004, 'tags'),
  upcoming(-10005, 'upcoming'),
  trash(-10006, 'trash'),
  allGroups(-10009, null),
  tomorrow(-100016, 'tomorrow'),
  abandoned(-100031, 'abandoned');

  const SpecialList(this.numericId, this.stringId);

  final int numericId;
  /// 문자열 ID. MVP API 에 문자열 ID 가 없는 목록(목록 그룹 전체)은 null. `tags` 는 Q14 결정(숨김 설정 키).
  final String? stringId;

  static SpecialList? fromNumeric(int id) {
    for (final l in values) {
      if (l.numericId == id) return l;
    }
    return null;
  }

  static SpecialList? fromString(String id) {
    for (final l in values) {
      if (l.stringId == id) return l;
    }
    return null;
  }
}

enum ListScreen { completed, abandoned, trash, general }

/// 목록 ID 를 완료됨 → 포기함 → 휴지통 → 그 밖 순으로 검사해 화면을 고른다.
ListScreen screenFor(SpecialList? list) {
  if (list == SpecialList.completed) return ListScreen.completed;
  if (list == SpecialList.abandoned) return ListScreen.abandoned;
  if (list == SpecialList.trash) return ListScreen.trash;
  return ListScreen.general;
}

/// 날짜순·우선순위순 정렬을 지원하지 않는 목록: 휴지통, 완료됨 (포기함은 들어가지 않는다).
bool supportsDateAndPrioritySort(SpecialList? list) =>
    list != SpecialList.trash && list != SpecialList.completed;

/// 「고정 관련 판정」이 참인 목록 = 고정할 수 있는 목록 [추정]: 휴지통, 포기함, 완료됨 (정책 [pinnableTrashAbandonedCompleted]).
bool isPinnable(
  SpecialList? list, {
  bool enabled = pinnableTrashAbandonedCompleted,
}) =>
    enabled &&
    (list == SpecialList.trash ||
        list == SpecialList.abandoned ||
        list == SpecialList.completed);

/// 하위 할 일 메뉴를 보여 주는 목록: 오늘, 내일, 최근 7일, 예정.
bool showsSubtaskMenu(SpecialList? list) =>
    list == SpecialList.today ||
    list == SpecialList.tomorrow ||
    list == SpecialList.week ||
    list == SpecialList.upcoming;

/// 숨김 설정을 보는 목록: 전체, 오늘, 내일, 최근 7일, 완료됨, 태그, 휴지통. 포기함·예정은 숨김 설정 대상이 아니다.
bool honorsHideSetting(SpecialList? list) => const {
  SpecialList.all,
  SpecialList.today,
  SpecialList.tomorrow,
  SpecialList.week,
  SpecialList.completed,
  SpecialList.tags,
  SpecialList.trash,
}.contains(list);

/// 할 일을 다른 목록으로 옮길 수 있는 조건 (§5.11.11): 대상 목록이 지금 목록과 다르다 (지금 목록 정보가 없으면 늘 가능).
bool canMoveToList({String? currentListId, required String targetListId}) =>
    currentListId == null || currentListId != targetListId;
