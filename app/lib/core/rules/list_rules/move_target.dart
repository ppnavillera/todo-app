/// 목록 이동 — spec.md §5.11.11 [확인] 「지금 목록과 다른 목록만 고를 수 있다」, 한도 §4.1·§5.3, 자손 함께는 Q105 [추정] (정책 `movedTaskTakesDescendants`).
library;

import '../policies/policies.dart';
import 'complete_children.dart';
import 'limits.dart';
import 'pin_targets.dart';

/// 이동 창의 줄 하나.
class MoveChoice {
  const MoveChoice({
    required this.id,
    required this.name,
    this.isClosed = false,
  });

  final String id;
  final String name;

  /// 보관(닫힌) 목록은 창에 나오지 않는다.
  final bool isClosed;
}

/// 이동 창에 나올 목록: 보관 목록을 뺀 나머지(입력 순서 그대로). 지금 목록도 나오지만 고를 수 없다 ([canMoveTo]).
List<MoveChoice> visibleMoveChoices(Iterable<MoveChoice> lists) => [
  for (final list in lists)
    if (!list.isClosed) list,
];

/// [targetId] 를 고를 수 있는가: 지금 목록(`currentListId`)과 다를 때만. 지금 목록 정보가 없으면(null) 늘 가능하다.
bool canMoveTo({required String? currentListId, required String targetId}) =>
    currentListId == null || currentListId != targetId;

/// 옮길 할 일들: 자기 + (정책이 켜져 있으면) 자손 전부. 삭제 표시가 있는 자손은 뺀다.
List<String> moveTargets(
  String taskId,
  List<ChildNode> all, {
  bool withDescendants = movedTaskTakesDescendants,
}) => withDescendants ? pinTargets(taskId, all) : [taskId];

/// 한도 검사에 넣을 옮기는 미완료 할 일 수 (`status` 가 0 인 것만).
int openCountToMove(Iterable<String> movedIds, List<ChildNode> all) {
  final byId = {for (final node in all) node.id: node};
  return movedIds.where((id) => (byId[id]?.status ?? 0) == 0).length;
}

/// 대상 목록이 옮기는 미완료 [moving] 개를 받을 수 있는가 (`checkListLimit` 의 `adding` 으로 검사한다. 받은편지함은 무료여도 Pro 한도로 본다).
bool moveWithinLimit({
  required int targetOpenCount,
  required int moving,
  required bool isPro,
  required bool targetIsInbox,
  required int freeLimit,
  required int proLimit,
}) {
  if (moving <= 0) {
    return true;
  }
  return checkListLimit(
    openCount: targetOpenCount,
    adding: moving,
    isPro: isPro,
    isInbox: targetIsInbox,
    isAllView: false,
    freeLimit: freeLimit,
    proLimit: proLimit,
  ).allowed;
}
