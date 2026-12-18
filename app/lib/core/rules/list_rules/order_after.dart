/// 새 할 일이 받을 정렬 값 — 이전 할 일 **바로 뒤** (spec.md §5.3 6 [확인], F4 5, 4B-2 계약 단계 1·A9).
///
/// 순서 값은 `tasks.sort_order` 이고 작을수록 앞이다 (`custom_order.dart`). 보이는 순서의 이웃 값을 읽을 때는 보기마다 따로 저장하는 `sort_orders` 덮어쓰기 값을 먼저 반영한다
/// (`effectiveOrder`, Q97 합친 값 규칙). 새 행은 덮어쓰기 값이 없으므로 이 값이 그대로 실제 순서 값이다.
library;

/// 보이는 순서의 한 줄: 할 일 ID 와 실제 순서 값 (덮어쓰기가 있으면 그 값).
class OrderedRow {
  const OrderedRow(this.id, this.order);

  final String id;
  final double order;
}

/// [visibleInOrder] (보이는 순서 그대로, 새 행이 들어갈 목록의 열린 줄들) 안에서 [previousId] 바로 뒤에 놓을 순서 값.
///
/// - 이전 할 일이 마지막이면 그 값 + 1.
/// - 아니면 이전 값과 다음 값의 **가운데**. 두 값 사이에 틈이 없으면(같은 값이 여럿인 새 목록의 기본값 0, 정밀도 한계) 이전 값 + 1 로 둔다 —
///   값이 같은 줄끼리는 보이는 순서가 원래 정해져 있지 않으므로 이 경우만 「바로 뒤」를 보장하지 못한다 (알려진 한계).
/// - 이전 할 일이 줄 목록에 없으면(다른 목록이거나 완료됨) [fallbackPreviousOrder] + 1 (없으면 0).
double newTaskOrderAfter({
  required String previousId,
  required List<OrderedRow> visibleInOrder,
  double? fallbackPreviousOrder,
}) {
  final index = visibleInOrder.indexWhere((row) => row.id == previousId);
  if (index < 0) {
    final base = fallbackPreviousOrder;
    return base == null ? 0 : base + 1;
  }
  final previous = visibleInOrder[index].order;
  if (index + 1 >= visibleInOrder.length) {
    return previous + 1;
  }
  final next = visibleInOrder[index + 1].order;
  if (next > previous) {
    final middle = (previous + next) / 2;
    if (previous < middle && middle < next) {
      return middle;
    }
  }
  return previous + 1;
}
