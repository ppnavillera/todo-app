/// 부모 완료 때 함께 닫을 하위 할 일 (spec §5.5 [추정], Q85, 수정안 D-53). 부모를 완료하면 미완료 자손 전부(손자까지)를 함께 완료한다.
/// 「되돌리기」는 부모만 미완료로 돌린다 (Q85 (1)).
library;

import '../policies/policies.dart';

/// 하위 할 일 판정에 쓰는 할 일의 값.
class ChildNode {
  const ChildNode({
    required this.id,
    this.parentId,
    this.status = 0,
    this.isDeleted = false,
    this.hasRepeat = false,
  });

  final String id;
  final String? parentId;

  /// 0 미완료, 2 완료, −1 포기.
  final int status;

  /// 삭제 표시(휴지통)가 켜졌는가.
  final bool isDeleted;

  /// 반복 규칙이 있는가.
  final bool hasRepeat;
}

/// [parentId] 를 완료할 때 같이 완료할 할 일의 ID 들 (위에서 아래, 입력 순서대로).
///
/// - [completeChildrenWithParent] 가 false 면 아무것도 같이 닫지 않는다 (00 §10 행 2).
/// - 범위는 [closeAllDescendants]: true 면 자손 전부(이미 완료한 중간 할 일 아래의 미완료도 포함), false 면 바로 아래 자식만.
/// - 반복 규칙이 있는 자손(과 그 아래)은 닫지 않는다 (spec §5.5 (새로 정함), 5A 계약 A40).
/// - 이미 끝난(완료·포기) 것과 삭제된 것은 건드리지 않는다. 삭제된 할 일의 자손도 닫지 않는다 (휴지통으로 간 가지).
List<String> descendantsToClose(
  String parentId,
  Iterable<ChildNode> tasks, {
  bool withParent = completeChildrenWithParent,
  bool all = closeAllDescendants,
}) {
  if (!withParent) {
    return const [];
  }
  final children = <String, List<ChildNode>>{};
  for (final t in tasks) {
    final p = t.parentId;
    if (p != null && !t.isDeleted) {
      children.putIfAbsent(p, () => []).add(t);
    }
  }
  final result = <String>[];
  final seen = <String>{parentId};
  void visit(String id) {
    for (final child in children[id] ?? const <ChildNode>[]) {
      if (!seen.add(child.id) || child.hasRepeat) {
        continue;
      }
      if (child.status == 0) {
        result.add(child.id);
      }
      if (all) {
        visit(child.id);
      }
    }
  }

  visit(parentId);
  return result;
}

/// 「되돌리기」가 미완료로 돌릴 할 일: 부모만 (Q85 (1)). 같이 닫힌 자손은 완료로 남는다.
List<String> undoCompleteTargets(String parentId) => [parentId];
