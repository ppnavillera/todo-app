/// 사용자 지정 순서 — 값 합치기, 새 할 일 맨 위, 끌어 놓은 뒤 값 다시 매김 (spec §4.10·§7.6, 4A-2 계약 단계 3·수정안 D-20).
///
/// 순서 값은 `tasks.sort_order`(목록 안 정렬 값, 00 §2.2)와 보기마다 따로 저장하는 `sort_orders`(`view_key` = `list:{listId}`, §7.6)다.
/// 값이 작을수록 앞이다. 모두 `double` 이다 (서버 열 `double precision`).
library;

import 'sort_group.dart';

/// 목록 보기의 `sort_orders.view_key` (spec §7.6 `list:{listId}`).
String listViewKey(String listId) => 'list:$listId';

/// 한 할 일의 실제 순서 값: `sort_orders` 에 그 보기의 값이 있으면 그것이 이기고, 없으면 `tasks.sort_order` (§4.10 값 합치기).
double effectiveOrder(String taskId, double taskSortOrder, Map<String, double> viewOverrides) =>
    viewOverrides[taskId] ?? taskSortOrder;

/// 새 할 일이 받을 순서 값 — 목록 **맨 위** (spec-ext L720 「목록 맨 위에 넣기」 [확인: 원본 화면], 수정안 D-20). 상수가 아니라 모듈 규칙이다.
/// [existing] 은 그 보기에서 보이는 줄들의 실제 순서 값(완료·삭제된 것을 빼고 [effectiveOrder] 로 합친 값)이다.
/// 비어 있으면 0, 아니면 가장 작은 값 − 1.
double newTaskOrderAtTop(Iterable<double> existing) {
  var lowest = double.infinity;
  for (final v in existing) {
    if (v < lowest) {
      lowest = v;
    }
  }
  return lowest.isInfinite ? 0 : lowest - 1;
}

/// 끌어 놓을 수 있는 보기인가 (A41): 일반 목록이고, 정렬이 사용자 지정 순서이고, 그룹이 없음(또는 「사용자 설정」)일 때만.
/// 그룹이 있거나 특수·태그·폴더 보기에서는 끌려도 순서가 바뀌지 않는다.
bool dragReorderAllowed({
  required bool isListView,
  required SortKey sort,
  required SortKey group,
}) => isListView && sort == SortKey.customOrder && (group == SortKey.none || group == SortKey.customOrder);

/// 끌어 놓은 뒤 저장할 값 (`PUT /sort-orders/{viewKey}` 로 보낼 행들).
///
/// [idsInNewOrder] 는 놓은 뒤의 줄 순서 전체(같은 단계의 줄만 — 하위 할 일이 섞이면 안 된다), [current] 는 놓기 전의 실제 순서 값,
/// [movedId] 는 끌린 줄이다. 이웃 두 줄 값 사이에 들어갈 틈이 있으면 **끌린 줄 하나만** 이웃 사이(중간값, 끝이면 바깥쪽 ±1)로 바꾸고,
/// 나머지 줄의 값이 같거나 뒤집혀 있거나(기본값 0 이 여럿인 새 목록 등) 틈이 없으면 **모든 줄을 1, 2, 3 … 으로 다시 매긴다**.
Map<String, double> orderAfterDrop({
  required List<String> idsInNewOrder,
  required Map<String, double> current,
  required String movedId,
}) {
  final index = idsInNewOrder.indexOf(movedId);
  if (index < 0) {
    return const {};
  }
  Map<String, double> renumber() => {
    for (var i = 0; i < idsInNewOrder.length; i++) idsInNewOrder[i]: (i + 1).toDouble(),
  };
  double? value(int i) => i < 0 || i >= idsInNewOrder.length ? null : current[idsInNewOrder[i]];
  if (idsInNewOrder.any((id) => !current.containsKey(id))) {
    return renumber();
  }
  // 놓기 전에도 나머지 줄의 값이 순서대로 엄격하게 커야 이웃 사이 값이 순서를 지킨다 (기본값 0 이 여럿이면 다시 매긴다).
  double? previous;
  for (final id in idsInNewOrder) {
    if (id == movedId) {
      continue;
    }
    final v = current[id]!;
    if (previous != null && !(previous < v)) {
      return renumber();
    }
    previous = v;
  }
  final before = value(index - 1);
  final after = value(index + 1);
  if (before != null && after != null) {
    if (!(before < after)) {
      return renumber();
    }
    final mid = (before + after) / 2;
    return before < mid && mid < after ? {movedId: mid} : renumber();
  }
  if (before != null) {
    return {movedId: before + 1};
  }
  if (after != null) {
    return {movedId: after - 1};
  }
  return {movedId: current[movedId]!};
}
