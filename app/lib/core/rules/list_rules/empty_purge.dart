/// 빈 할 일 정리 — spec.md §5.2 「빈 할 일 정리」, F3 6, 00 §5.2 R6 `p_empty_task_only`. 정리 대상 좁히기는 Q124 [추정] (사람 결정 H-r, 수정안 D-63).
///
/// 닫을 때(상세에서 빠질 때) 그 할 일을 휴지통을 거치지 않고 영구 삭제하는 것은 **다섯이 모두 참일 때뿐**이다:
/// ① 이 상세에서 새로 만든 행이다 ② 상세를 연(만든) 때의 제목·본문이 비어 있었다 ③ 지금 제목·본문이 비어 있다 ④ 딸린 행(체크리스트 항목·하위 할 일)과 딸린 첨부(삭제 표시가 아닌 것, 올리는 중인 것 포함)가 없다 (4B-3) ⑤ 날짜·반복이 없다 (2026-12-26 사람 결정).
/// 하나라도 아니면 정리하지 않는다. 그래서 **기존 할 일은 글을 모두 지워도, 비어 있던 기존 행을 열었다 닫아도 지워지지 않는다**(A12).
///
/// 「바뀐 것이 없다」는 저장 성공 때마다 갱신되는 자동 저장 사본(`DetailOriginal`, Q108)이 아니라 **열 때 사본**([OpenedCopy])과 비교한다.
/// 둘을 섞으면 자동 저장이 `''` 을 저장해 사본을 갱신한 뒤 「비었고 바뀐 것 없음」이 되어 기존 할 일이 사라진다 (4B-2 평가 1회차 C1).
library;

import '../policies/policies.dart';

/// 열 때 사본: 상세를 연(새 행이면 만든) 순간의 제목·본문. 이 상세가 닫힐 때까지 바뀌지 않는다 (자동 저장 사본 `DetailOriginal` 과 따로 둔다).
class OpenedCopy {
  const OpenedCopy({required this.title, required this.content});

  final String title;
  final String content;

  bool get isEmpty => title.isEmpty && content.isEmpty;
}

/// 닫을 때 영구 삭제할 빈 할 일인가. 공백만 있는 제목·본문은 「비었다」가 아니다 (spec 이 비었다고만 적었고 자르는 규칙이 없다, Q117).
///
/// [createdInThisDetail] 은 이 상세에서 새로 만든 행인가(메모리에만 있는 표시), [opened] 는 열 때 사본, [title]·[content] 는 지금 칸의 글,
/// [hasDependents] 는 삭제 표시가 아닌 체크리스트 항목·하위 할 일이 있는가, [attachmentCount] 는 삭제 표시가 아닌 첨부 수와 올리는 중인 첨부 수의 합이다
/// (올리는 중에 상세가 닫혀도 올리기는 이어지므로 그 할 일을 지우면 안 된다, 4B-3 A31).
/// [hasSchedule] 은 그 행에 날짜나 반복이 있는가다.
/// 정책 셋은 인자로 받아 테스트가 뒤집어 볼 수 있다: [onlyNewlyCreated] (Q124), [keepsWithDependents] (Q117), [keepsWithSchedule].
bool shouldPurgeEmptyTask({
  required bool createdInThisDetail,
  required OpenedCopy opened,
  required String title,
  required String content,
  required bool hasDependents,
  int attachmentCount = 0,
  bool hasSchedule = false,
  bool onlyNewlyCreated = emptyPurgeOnlyNewlyCreated,
  bool keepsWithDependents = emptyPurgeKeepsTaskWithDependents,
  bool keepsWithSchedule = emptyPurgeKeepsTaskWithSchedule,
}) {
  if (onlyNewlyCreated && !createdInThisDetail) {
    return false;
  }
  if (keepsWithDependents && (hasDependents || attachmentCount > 0)) {
    return false;
  }
  if (keepsWithSchedule && hasSchedule) {
    return false;
  }
  return opened.isEmpty && title.isEmpty && content.isEmpty;
}
