/// 하위 할 일 추가의 갈래를 정하는 설정 값 (spec §5.5 F5 5 [확인], spec-ext §19.2 C15 「코드 기본 true」, 4B-2 계약 단계 4·A27·A28).
///
/// 「빠른 추가 바」 설정이 **켜져 있으면** 하위 할 일 추가는 빠른 추가 팝업(결과 모드)을 열고, **꺼져 있으면** 빈 하위 행을 만들어 새 상세로 바로 간다.
/// 설정 화면(스프린트 9, ITEM-274)이 생기면 그 값을 읽는다. 지금은 설정 값이 없으므로 켜짐이 기본이다. 이 값을 읽는 곳은 `TaskDetailView.quickAddBarEnabled`
/// 의 기본값 한 군데이고, 꺼짐 갈래는 위젯 테스트가 그 인자를 바꿔 본다 (ITEM-157 step 3).
library;

const bool quickAddBarEnabledDefault = true;

/// 하위 할 일 칸에 새로 더하는 하위 행의 정렬 값: 지금 있는 하위들의 가장 큰 값 + 1 (없으면 1). 하위 칸은 정렬 값이 작은 것이 위라 새 하위가 맨 아래에 놓인다.
double nextChildOrder(Iterable<num?> existingOrders) {
  var last = 0.0;
  for (final value in existingOrders) {
    final v = value?.toDouble() ?? 0;
    if (v > last) {
      last = v;
    }
  }
  return last + 1;
}
