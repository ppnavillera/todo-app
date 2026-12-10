/// 「스마트 목록에 표시」 창의 두 선택지와 저장값 `lists.smart_list_mode`(1~3)의 대응 (spec §4.2·§5.11.12, 4A-2 계약 ITEM-131).
///
/// 개인 목록에서는 「모든 작업」(1)과 「표시하지 않음」(3) 둘 중에서 고른다 [확인: 원본 화면]. 3 이 「표시하지 않음」이라는 대응은 [추정] 이고
/// `smartListMode3HiddenForSoloUse` 와 같은 값이다. 값 2 는 공유·팀 목록용이라 「모든 작업」으로 보이고, 사용자가 다른 쪽을 고르기 전에는 바꾸지 않는다.
library;

enum SmartChoice { allTasks, hidden }

/// 저장값이 창에서 보이는 선택. 1·2·모르는 값은 「모든 작업」, 3 은 「표시하지 않음」.
SmartChoice smartChoiceOf(int mode) => mode == 3 ? SmartChoice.hidden : SmartChoice.allTasks;

/// 창에서 [pick] 을 눌렀을 때의 새 저장값. 이미 그 선택으로 보이던 값이면(예: 저장값 2 에서 「모든 작업」) 그대로 둔다.
int smartModeAfterPick(SmartChoice pick, int current) {
  if (smartChoiceOf(current) == pick) {
    return current;
  }
  return pick == SmartChoice.hidden ? 3 : 1;
}
