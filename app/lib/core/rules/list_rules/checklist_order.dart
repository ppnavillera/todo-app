/// 체크리스트 항목의 보이는 순서 — Q83 (8)·수정안 D-15: 체크한 항목은 목록 아래로 내려가고, 체크를 풀면 원래 자리로 돌아온다.
/// 저장 순서(`sort_order`)는 그대로이고 보이는 순서만 바뀐다 [추정] (Q110). spec.md §5.5.
library;

/// 보이는 순서의 항목 번호들. 미완료 항목을 저장 순서대로, 그 뒤에 체크한 항목을 저장 순서대로 둔다.
/// [checked] 는 저장 순서의 체크 여부이고, 돌려주는 값은 그 목록의 번호다.
List<int> checklistDisplayOrder(List<bool> checked) => [
  for (var i = 0; i < checked.length; i++)
    if (!checked[i]) i,
  for (var i = 0; i < checked.length; i++)
    if (checked[i]) i,
];
