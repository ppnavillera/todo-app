/// 체크리스트 진행률·자동 완료 — spec.md §4.5, §5.5 [확인].
library;

import '../policies/policies.dart';

/// 진행률(0~100): 체크 수 ÷ 전체 × 100 반올림 (3개 중 1개 → 33, 2개 → 67). 하위 할 일은 세지 않는다.
/// 이미 완료된 할 일이면 다시 계산하지 않고 [current] 를 그대로 둔다. 항목이 0개여도 그대로.
int checklistProgress({
  required int checked,
  required int total,
  required bool alreadyCompleted,
  required int current,
}) {
  if (alreadyCompleted || total == 0) {
    return current;
  }
  return (checked * 100 / total).round();
}

/// 마지막 항목을 완료해 모든 항목이 완료되면 할 일도 완료한다. 조건: 할 일이 미완료이고 저장된 ID 가 있으며, 그 할 일의
/// 하위 할 일이 모두 완료돼 있다.
bool shouldAutoComplete({
  required bool allItemsChecked,
  required bool taskOpen,
  required bool hasSavedId,
  required bool allChildrenDone,
}) => allItemsChecked && taskOpen && hasSavedId && allChildrenDone;

/// 부모 할 일을 완료할 때 함께 완료할 미완료 하위 할 일의 ID — 정책 [completeChildrenWithParent](추정, 기본 함께 완료).
/// [children] 은 (ID, 상태) 쌍, 상태 0 이 미완료.
List<String> childrenToCompleteWithParent(
  List<({String id, int status})> children, {
  bool completeChildren = completeChildrenWithParent,
}) => completeChildren
    ? [
        for (final c in children)
          if (c.status == 0) c.id,
      ]
    : const [];
