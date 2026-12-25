/// 선택 모드의 상태와 선택 동작 — spec.md F9 1·§5.11.3·§5.11.6·§5.11.8 / 6A 계약 D10·D11·결A10, 6B 결B4·B7. 순수 Dart.
library;

import '../policies/policies.dart';
import '../undo/undo_queue.dart';

/// 선택 모드가 뜬 화면.
enum SelectionContext {
  /// 일반·특수·태그·폴더 목록 (목록 아래 완료 칸 포함).
  list,

  /// 「완료」 목록.
  completed,

  /// 휴지통.
  trash,
}

/// §5.11.8 [확인: 원본 화면] `6-12c`: 휴지통에서는 길게 눌러도 아무 일 없고 ⋮ 「선택」으로만 들어간다.
bool longPressEntersSelection(SelectionContext context) =>
    context != SelectionContext.trash;

enum LongPressRelease { select, drag }

/// §4.10 결A10: 길게 누른 채 [movedDistance] (논리 픽셀) 만큼 움직였으면 끌어 순서 바꾸기, 그대로 떼면 선택.
LongPressRelease judgeLongPress(double movedDistance) =>
    movedDistance > longPressDragSlop
    ? LongPressRelease.drag
    : LongPressRelease.select;

/// 선택 모드 상태. 바뀌면 새 값을 만든다. 꺼져 있을 때의 고르기는 아무 일도 하지 않는다.
class Selection {
  const Selection.off() : active = false, ids = const {};

  Selection._(Iterable<String> ids)
    : active = true,
      ids = Set.unmodifiable(ids);

  final bool active;
  final Set<String> ids;

  int get count => ids.length;

  bool contains(String id) => ids.contains(id);

  /// 선택 모드를 켠다. 길게 누르기·오른쪽 클릭은 [id] 를 골라 「1 선택됨」, ⋮ 「선택」은 「0 선택됨」.
  Selection enter([String? id]) => Selection._({?id});

  /// ← ·뒤로가기·동작 실행 뒤.
  Selection exit() => const Selection.off();

  /// 하나를 뒤집는다. 마지막 하나를 빼도 선택 모드는 남는다.
  Selection toggle(String id) {
    if (!active) {
      return this;
    }
    return Selection._(ids.contains(id) ? ids.difference({id}) : {...ids, id});
  }

  /// [visible] 이 모두 골라져 있는가 (「모두 선택 취소」를 보일 때). 보이는 행이 없으면 거짓.
  bool allSelected(Iterable<String> visible) =>
      visible.isNotEmpty && visible.every(ids.contains);

  /// 아래 줄 「모두 선택」/「모두 선택 취소」 (`6-05`·`6-10`).
  Selection toggleAll(Iterable<String> visible) {
    if (!active) {
      return this;
    }
    return allSelected(visible)
        ? Selection._(const <String>{})
        : Selection._({...ids, ...visible});
  }

  /// 묶음 머리의 선택 원: 그 묶음만 모두 고르거나 모두 뺀다.
  Selection toggleGroup(Iterable<String> group) {
    if (!active) {
      return this;
    }
    return allSelected(group)
        ? Selection._(ids.difference(group.toSet()))
        : Selection._({...ids, ...group});
  }

  /// 목록에서 빠진 것은 선택에서도 뺀다 (6B A134). [existing] 은 지금 고를 수 있는 모든 ID.
  Selection retain(Set<String> existing) =>
      active ? Selection._(ids.where(existing.contains)) : this;
}

/// 아래 줄의 단추 (왼쪽 「모두 선택」 말고).
enum SelectionAction { date, move, delete, more }

/// 더보기 안의 줄.
enum SelectionMoreItem {
  complete,
  reopen,
  completedAt,
  priority,
  tags,
  restore,
  purge,
}

/// `6-05`(목록)·`6-10`(완료: 「날짜」 없음)·`6-12d`(휴지통: 더보기만).
List<SelectionAction> selectionActions(SelectionContext context) =>
    switch (context) {
      SelectionContext.list => const [
        SelectionAction.date,
        SelectionAction.move,
        SelectionAction.delete,
        SelectionAction.more,
      ],
      SelectionContext.completed => const [
        SelectionAction.move,
        SelectionAction.delete,
        SelectionAction.more,
      ],
      SelectionContext.trash => const [SelectionAction.more],
    };

/// 더보기 줄. 일반 목록은 고른 것이 **모두** 닫힌 것이면 「취소 완료」, 아니면 「완료」(섞여 있어도 각각 뒤집는다, [planStatusToggle]).
/// 일반 목록의 고정·중요도·태그 등(`6-06`)은 E3·E4 라 두지 않는다.
List<SelectionMoreItem> selectionMoreItems(
  SelectionContext context, {
  Iterable<int> selectedStatuses = const [],
}) => switch (context) {
  SelectionContext.list => [
    selectedStatuses.isNotEmpty && selectedStatuses.every((s) => s != 0)
        ? SelectionMoreItem.reopen
        : SelectionMoreItem.complete,
  ],
  SelectionContext.completed => const [
    SelectionMoreItem.reopen,
    SelectionMoreItem.completedAt,
    SelectionMoreItem.priority,
    SelectionMoreItem.tags,
  ],
  SelectionContext.trash => const [
    SelectionMoreItem.restore,
    SelectionMoreItem.purge,
  ],
};

/// 결B7: 0개를 골랐으면 아래 줄의 「날짜」·「이동」·「삭제」와 더보기 안의 줄이 흐리고 눌러도 아무 일 없다.
/// 더보기 단추 자체는 열 수 있다 (`6-12d`).
bool selectionItemsEnabled(Selection selection) => selection.count > 0;

/// 더보기 안의 줄을 진하게 그리는가. 휴지통은 0개여도 진하다 [trashEmptySelectionMoreLooksEnabled]
/// (누를 수 있는지는 [selectionItemsEnabled]).
bool selectionMoreLooksEnabled(SelectionContext context, Selection selection) =>
    selectionItemsEnabled(selection) ||
    (context == SelectionContext.trash && trashEmptySelectionMoreLooksEnabled);

/// §5.11.6 [확인] 선택 일괄 완료는 상태를 한꺼번에 뒤집는다.
class StatusTogglePlan {
  const StatusTogglePlan({
    required this.complete,
    required this.reopen,
    required this.before,
  });

  /// 미완료 → 완료.
  final List<String> complete;

  /// 완료·포기 → 미완료.
  final List<String> reopen;

  /// ↶ 에 쓸 직전 상태 (완료였던 것은 원래 `completed_at`, 6A D11).
  final List<StatusBefore> before;
}

StatusTogglePlan planStatusToggle(Iterable<StatusBefore> selected) {
  final before = selected.toList(growable: false);
  return StatusTogglePlan(
    complete: [
      for (final s in before)
        if (s.status == 0) s.id,
    ],
    reopen: [
      for (final s in before)
        if (s.status != 0) s.id,
    ],
    before: before,
  );
}
