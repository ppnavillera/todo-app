/// 체크리스트 항목을 되돌릴 때의 순서와 갱신 지연 — spec.md §5.11.5 체크박스 표·§5.5 [확인].
///
/// 항목을 미완료로 바꾸면 모든 항목이 완료돼 있었던 할 일(부모)을 **먼저** 미완료로 되돌리고, 420ms 뒤 갱신한다.
/// [확인] 이라 `policies.dart` 가 아니라 이 모듈 안의 이름 있는 상수다 (`complete_refresh.dart` 의 150ms 와 같은 자리, 4B-1 계약 8장 새 값 표).
library;

/// 항목을 되돌린 뒤 목록·진행률을 갱신하기까지의 시간 (420ms).
const Duration checklistUncheckRefreshDelay = Duration(milliseconds: 420);

/// 항목을 미완료로 되돌릴 때 부모를 먼저 미완료로 되돌려야 하는가: 부모가 완료이고 되돌리기 전에 모든 항목이 완료였을 때.
bool reopenParentFirst({
  required bool parentCompleted,
  required bool allItemsCheckedBefore,
}) => parentCompleted && allItemsCheckedBefore;
