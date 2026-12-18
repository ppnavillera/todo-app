/// 「저장 후 새로 만들기」가 이전 할 일에서 물려받는 것과 한도 검사 — spec.md §5.3 1·3·4 (F4), Q118·Q125, 4B-2 계약 단계 1·A9·A10.
///
/// 물려받는 것: **목록**(이전 할 일의 목록, [saveAndNewTakesPreviousTaskList] `[추정] (spec 은 [미확인])`), **모드**(`kind`: 텍스트/체크리스트)와 **노트 여부**.
/// 부모·태그·날짜·우선순위는 물려받지 않는다 (§5.3 4: 칸은 MVP 에 없어 뺀다). 예정 목록의 초기 날짜(F4 4)는 예정 목록이 스프린트 7 이라 하지 않는다.
library;

import '../policies/policies.dart';
import 'limits.dart';

/// 새 행이 가질 값 (넣기 때 보낼 열 `list_id`·`kind`).
class NewTaskInherit {
  const NewTaskInherit({required this.listId, required this.kind});

  final String listId;

  /// `text`·`checklist`·`note` (00 §2.2 `tasks.kind`).
  final String kind;

  @override
  bool operator ==(Object other) =>
      other is NewTaskInherit && other.listId == listId && other.kind == kind;

  @override
  int get hashCode => Object.hash(listId, kind);

  @override
  String toString() => 'NewTaskInherit($listId, $kind)';
}

/// 이전 할 일의 목록·종류로 새 행의 값을 정한다.
///
/// [takesPreviousList] 가 꺼져 있으면(정책 되돌림) 상세를 연 보기의 목록 [viewListId] 를 쓰고, 그것도 없으면 이전 할 일의 목록이다.
/// 종류는 늘 이전 할 일의 것이다 (`text`·`checklist`·`note`). 모르는 값이면 `text`.
NewTaskInherit newTaskInheritFrom({
  required String previousListId,
  required String previousKind,
  String? viewListId,
  bool takesPreviousList = saveAndNewTakesPreviousTaskList,
}) {
  final listId = takesPreviousList
      ? previousListId
      : (viewListId ?? previousListId);
  const known = {'text', 'checklist', 'note'};
  return NewTaskInherit(
    listId: listId,
    kind: known.contains(previousKind) ? previousKind : 'text',
  );
}

/// §5.3 1: 새 행이 들어갈 목록의 한도 검사. [openCount] 는 그 목록의 **미완료** 할 일 수(삭제 표시 제외, 지금 상세의 할 일도 그 목록 것이면 들어 있다), 이번에 더하는 수는 1.
/// Pro 의 받은편지함은 검사하지 않고, 무료의 받은편지함·**전체 보기에서 연 상세**는 Pro 한도로 본다 (`checkListLimit`). 한도 값은 `plan_limits` 에서 받는다.
ListLimitCheck saveAndNewLimitCheck({
  required int openCount,
  required bool isPro,
  required bool targetIsInbox,
  required bool openedFromAllView,
  required int freeLimit,
  required int proLimit,
}) => checkListLimit(
  openCount: openCount,
  isPro: isPro,
  isInbox: targetIsInbox,
  isAllView: openedFromAllView,
  freeLimit: freeLimit,
  proLimit: proLimit,
);
