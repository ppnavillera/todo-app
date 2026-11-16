/// 하위 할 일 깊이 — spec.md §5.5 [확인].
///
/// 부모를 따라 올라가며 조상 수를 센다. **조상이 4개면 추가할 수 없다.** 부모를 찾지 못하면 거기서 세기를 멈춘다.
/// 그래서 최대 깊이는 5단계(최상위 + 아래 4단계)다.
library;

/// §5.5 [확인] 조상이 이 수에 닿으면 하위 할 일을 추가할 수 없다.
const int maxAncestors = 4;

/// [taskId] 의 조상 수. [parentOf] 는 할 일 ID 의 부모 ID 를 돌려준다 (최상위이거나 못 찾으면 null → 멈춤).
int ancestorCount(String taskId, String? Function(String id) parentOf) {
  var count = 0;
  var current = parentOf(taskId);
  final seen = <String>{taskId};
  while (current != null && seen.add(current)) {
    count++;
    if (count >= maxAncestors) {
      break;
    }
    current = parentOf(current);
  }
  return count;
}

/// 하위 할 일을 추가할 수 있는가 (조상 수가 4 미만이어야 한다. 표: 0 가능, 3 가능, 4 불가).
bool canAddSubtask(String taskId, String? Function(String id) parentOf) =>
    ancestorCount(taskId, parentOf) < maxAncestors;
