/// 부모 연결 — 후보 찾기·깊이 검사·목록 옮김·고른 상태. spec.md §5.5 「부모 연결」·F5 7·§7.6 `parentId` [추정]·[확인: 원본 화면 22], Q121, 4B-2 계약 단계 1·A30·A31.
///
/// 후보는 서버 R14 를 부르지 않고 로컬 DB 에서 같은 규칙으로 찾는다 (오프라인에서도 된다). 순수 Dart.
library;

import '../policies/policies.dart';
import 'complete_children.dart';
import 'depth.dart';
import 'move_target.dart';
import 'subtask_rules.dart';

/// 후보 판정에 쓰는 할 일의 값.
class ParentTask {
  const ParentTask({
    required this.id,
    required this.title,
    required this.listId,
    this.parentId,
    this.kind = 'text',
    this.status = 0,
    this.isDeleted = false,
  });

  final String id;
  final String title;
  final String listId;
  final String? parentId;

  /// `text`·`checklist`·`note`.
  final String kind;

  /// 0 미완료, 2 완료, −1 포기.
  final int status;

  /// 삭제 표시(휴지통)가 켜졌는가.
  final bool isDeleted;
}

/// [selfId] 의 자손 ID 들 (삭제 표시가 있는 할 일은 뺀다). 부모를 따라 내려간다.
Set<String> descendantIdsOf(String selfId, Iterable<ParentTask> all) {
  final byParent = <String, List<String>>{};
  for (final task in all) {
    final parent = task.parentId;
    if (parent != null && !task.isDeleted) {
      byParent.putIfAbsent(parent, () => []).add(task.id);
    }
  }
  final out = <String>{};
  void walk(String id) {
    for (final child in byParent[id] ?? const <String>[]) {
      if (child != selfId && out.add(child)) {
        walk(child);
      }
    }
  }

  walk(selfId);
  return out;
}

/// 부모 후보: 미완료 할 일(노트 제외)이고, 휴지통·보관 목록에 있지 않고, 자기 자신과 자손이 아닌 것. 입력 순서를 그대로 둔다 (정렬은 화면 몫).
/// [closedListIds] 는 보관(닫힌) 목록의 ID 들, [query] 는 제목 일부(앞뒤 공백을 지우고 대소문자를 가리지 않는다, 비면 거르지 않는다).
/// 완료된 할 일은 [includeCompleted] (정책 `parentCandidatesIncludeCompleted`)가 참일 때만 들어간다.
List<ParentTask> parentCandidates({
  required String selfId,
  required Iterable<ParentTask> tasks,
  Set<String> closedListIds = const {},
  String query = '',
  bool includeCompleted = parentCandidatesIncludeCompleted,
}) {
  final all = tasks.toList();
  final excluded = {selfId, ...descendantIdsOf(selfId, all)};
  final needle = query.trim().toLowerCase();
  return [
    for (final task in all)
      if (!excluded.contains(task.id) &&
          !task.isDeleted &&
          task.kind != 'note' &&
          (includeCompleted || task.status == 0) &&
          !closedListIds.contains(task.listId) &&
          (needle.isEmpty || task.title.toLowerCase().contains(needle)))
        task,
  ];
}

/// 깊이 검사: 후보 조상 수 + 1 + 내 하위 트리 높이 − 1 ≤ 4 (`maxAncestors`). [selfHeight] 는 `subtreeHeight` (자기만 있으면 1).
/// 예: 조상 3개인 후보에 자식이 있는 할 일(높이 2)을 붙이면 3 + 1 + 2 − 1 = 5 > 4 라 막고, 하위 없는 할 일(높이 1)은 4 라 된다.
bool parentLinkDepthOk({
  required int candidateAncestors,
  required int selfHeight,
}) => candidateAncestors + 1 + selfHeight - 1 <= maxAncestors;

/// 후보 [candidateId] 를 부모로 삼았을 때 깊이를 넘지 않는가 ([tasks] 는 삭제 표시 있는 것을 포함해도 된다).
bool parentLinkAllowed({
  required String selfId,
  required String candidateId,
  required Iterable<ParentTask> tasks,
}) {
  final all = tasks.toList();
  final byId = {for (final t in all) t.id: t};
  final childrenOf = <String, List<String>>{};
  for (final t in all) {
    final parent = t.parentId;
    if (parent != null && !t.isDeleted) {
      childrenOf.putIfAbsent(parent, () => []).add(t.id);
    }
  }
  final ancestors = ancestorCount(candidateId, (id) => byId[id]?.parentId);
  // 후보 자신도 조상 수에 들어가야 한다: 후보의 조상 수는 후보 위의 수이고, 붙이면 후보가 내 조상이 되므로 + 1 은 공식 안에 있다.
  final height = subtreeHeight(
    selfId,
    (id) => childrenOf[id] ?? const <String>[],
  );
  return parentLinkDepthOk(candidateAncestors: ancestors, selfHeight: height);
}

/// 연결로 목록이 바뀌어 옮길 할 일들: 부모의 목록이 같으면 비어 있다. 다르면 자기와 자손 전부 (정책 `parentLinkMovesToParentList` 가 꺼져 있으면 비어 있다).
List<String> parentLinkMoveIds({
  required String selfId,
  required String selfListId,
  required String parentListId,
  required Iterable<ParentTask> tasks,
  bool movesToParentList = parentLinkMovesToParentList,
}) {
  if (!movesToParentList || selfListId == parentListId) {
    return const [];
  }
  final nodes = [
    for (final t in tasks)
      ChildNode(
        id: t.id,
        parentId: t.parentId,
        status: t.status,
        isDeleted: t.isDeleted,
      ),
  ];
  return moveTargets(selfId, nodes);
}

/// 고른 상태 (한 번에 하나): [candidateId] 를 누르면 고르고, 이미 고른 것을 다시 누르면 해제하고, 다른 것을 누르면 바꾼다.
String? toggleParentSelection(String? selected, String candidateId) =>
    selected == candidateId ? null : candidateId;

/// ✓(`부모 연결 확인`)가 켜지는가: 후보 하나를 골랐고 그 후보가 지금 후보 전체(검색으로 거르기 전)에 있다.
bool parentConfirmEnabled({
  required String? selectedId,
  required Iterable<ParentTask> allCandidates,
}) => selectedId != null && allCandidates.any((c) => c.id == selectedId);
