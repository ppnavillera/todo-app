/// 상단 고정·해제의 대상 — spec.md §4.5 pinnedAt. 고정하면 자기와 **모든 자손**(부모 − 자식 − 손자…)의 `pinned_at` 을 넣는다.
/// 풀 때 자손도 푸는지는 [미확인] (정책 `unpinAlsoUnpinsDescendants`, Q112).
library;

import '../policies/policies.dart';
import 'complete_children.dart';

/// 고정할 할 일 ID 들: [taskId] 자신과 자손 전부(삭제 표시가 있는 것은 뺀다). 순서는 자기 → 자손.
List<String> pinTargets(String taskId, List<ChildNode> all) => [
  taskId,
  ..._descendantIds(taskId, all),
];

/// 해제할 할 일 ID 들: 정책이 켜져 있으면 자기와 자손 전부, 아니면 자기뿐.
List<String> unpinTargets(
  String taskId,
  List<ChildNode> all, {
  bool alsoDescendants = unpinAlsoUnpinsDescendants,
}) => alsoDescendants ? [taskId, ..._descendantIds(taskId, all)] : [taskId];

List<String> _descendantIds(String taskId, List<ChildNode> all) {
  final byParent = <String, List<ChildNode>>{};
  for (final node in all) {
    final parent = node.parentId;
    if (parent != null && !node.isDeleted) {
      byParent.putIfAbsent(parent, () => []).add(node);
    }
  }
  final out = <String>[];
  final seen = <String>{taskId};
  void walk(String id) {
    for (final child in byParent[id] ?? const <ChildNode>[]) {
      if (seen.add(child.id)) {
        out.add(child.id);
        walk(child.id);
      }
    }
  }

  walk(taskId);
  return out;
}
