/// 한도 비교 — spec.md §5.3·§5.4 [확인]. 한도 값은 `plan_limits` 에 해당하는 인자로 받는다 (규칙에 숫자를 적지 않는다).
library;

/// 목록당 미완료 할 일 수 + 이번에 더할 수가 한도보다 **작아야** 통과한다.
bool underListLimit({
  required int openCount,
  int adding = 1,
  required int limit,
}) => openCount + adding < limit;

/// 새 할 일을 더할 때(저장 후 새로 만들기 등)의 목록 한도 검사 결과.
class ListLimitCheck {
  const ListLimitCheck({
    required this.checked,
    required this.allowed,
    this.limit,
  });

  /// 검사를 했는가 (Pro 사용자의 받은편지함은 검사하지 않는다).
  final bool checked;
  final bool allowed;
  final int? limit;
}

/// §5.3 1번: Pro 사용자의 받은편지함은 검사하지 않고, 무료 사용자의 받은편지함·전체 보기는 Pro 한도값으로 검사한다. 그 밖(무료 일반
/// 목록)은 무료 한도, Pro 일반 목록은 Pro 한도.
ListLimitCheck checkListLimit({
  required int openCount,
  int adding = 1,
  required bool isPro,
  required bool isInbox,
  required bool isAllView,
  required int freeLimit,
  required int proLimit,
}) {
  if (isPro && isInbox) {
    return const ListLimitCheck(checked: false, allowed: true);
  }
  final limit = (isPro || isInbox || isAllView) ? proLimit : freeLimit;
  return ListLimitCheck(
    checked: true,
    allowed: underListLimit(openCount: openCount, adding: adding, limit: limit),
    limit: limit,
  );
}

/// §5.4 체크리스트로 바꿀 때: 무료 사용자는 「항목 수 − 1 < 하위 항목 한도」여야 통과한다 (한도 값은 `plan_limits` 에서 받는다).
/// Pro 사용자는 검사하지 않는다.
bool checklistConversionAllowed({
  required int itemCount,
  required bool isPro,
  required int subtaskLimit,
}) => isPro || itemCount - 1 < subtaskLimit;

/// §5.11.5 미완료로 되돌릴 때도 목록 한도를 검사한다 (한도를 넘으면 되돌리지 않고 목록만 갱신).
bool uncompleteAllowed({
  required int openCount,
  required bool isPro,
  required bool isInbox,
  required bool isAllView,
  required int freeLimit,
  required int proLimit,
}) => checkListLimit(
  openCount: openCount,
  isPro: isPro,
  isInbox: isInbox,
  isAllView: isAllView,
  freeLimit: freeLimit,
  proLimit: proLimit,
).allowed;

/// §4.1·§4.6 체크리스트 항목을 하나 더 넣을 수 있는가 (4B-1, 항목 한도): 지금 항목 수가 한도보다 작아야 한다 (무료 19 · Pro 199).
/// 한도 값은 `plan_limits` 에서 받는다. Pro 는 Pro 한도로 본다 (서버 T6 도 Pro 한도를 막는다).
bool checklistItemAddAllowed({
  required int itemCount,
  required bool isPro,
  required int freeLimit,
  required int proLimit,
}) => itemCount < (isPro ? proLimit : freeLimit);
