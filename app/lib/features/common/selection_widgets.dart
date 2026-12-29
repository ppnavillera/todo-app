/// 선택 모드의 머리글·선택 원·아래 줄 (`6-05`·`6-10`·`6-12c`·`6-12d`). 상태는 `core/rules/selection` 의 [Selection] 이고
/// 이 위젯들은 그리기만 한다. 6A 의 일반 목록도 같은 것을 쓴다.
library;

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../core/rules/selection/selection.dart';
import '../closed_lists/closed_strings.dart' as cs;

const Color _ringColor = Color(0xFFABADAD);

/// 아래 줄의 높이.
const double selectionBarHeight = 56;

/// 머리글 「← N 선택됨」.
class SelectionTopBar extends StatelessWidget implements PreferredSizeWidget {
  const SelectionTopBar({super.key, required this.count, required this.onEnd});

  final int count;
  final VoidCallback onEnd;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) => AppBar(
    automaticallyImplyLeading: false,
    titleSpacing: 0,
    leading: Semantics(
      container: true,
      button: true,
      label: cs.a11yEndSelection,
      onTap: onEnd,
      excludeSemantics: true,
      child: IconButton(
        icon: const Icon(Icons.arrow_back, color: popupTextColor),
        onPressed: onEnd,
      ),
    ),
    title: Text(
      cs.selectedCountTitle(count),
      style: const TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: popupTextColor,
      ),
    ),
  );
}

/// 행·묶음 머리 앞의 선택 원.
class SelectionCircle extends StatelessWidget {
  const SelectionCircle({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.ringColor,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// 안 고른 원의 테두리 색. 없으면 회색. 중요도가 있는 줄은 그 색이다 (`6-05`).
  final Color? ringColor;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: label,
    selected: selected,
    onTap: onTap,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: 30,
        height: 44,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Icon(
            selected ? Icons.check_circle : Icons.circle_outlined,
            size: 20,
            color: selected ? appPrimaryColor : ringColor ?? _ringColor,
          ),
        ),
      ),
    ),
  );
}

/// 아래 줄: 왼쪽 「모두 선택」/「모두 선택 취소」, 오른쪽 [actions] 의 아이콘.
class SelectionBottomBar extends StatelessWidget {
  const SelectionBottomBar({
    super.key,
    required this.selection,
    required this.visibleIds,
    required this.actions,
    required this.moreItems,
    required this.onToggleAll,
    required this.onAction,
    required this.onMore,
    this.moreColor = popupTextColor,
    this.moreLooksEnabled,
  });

  /// 더보기 단추(⋮)의 색.
  final Color moreColor;

  /// 더보기 안의 줄을 진하게 그리는가. null 이면 누를 수 있을 때만.
  final bool? moreLooksEnabled;

  final Selection selection;

  /// 「모두 선택」의 대상 (지금 보이는 줄).
  final List<String> visibleIds;
  final List<SelectionAction> actions;
  final List<SelectionMoreItem> moreItems;
  final VoidCallback onToggleAll;

  /// [SelectionAction.more] 는 오지 않는다.
  final ValueChanged<SelectionAction> onAction;
  final ValueChanged<SelectionMoreItem> onMore;

  @override
  Widget build(BuildContext context) {
    final all = selection.allSelected(visibleIds);
    // 결B7: 0개면 흐리고 눌러도 아무 일 없다. 더보기 단추는 열린다.
    final enabled = selectionItemsEnabled(selection);
    return SafeArea(
      top: false,
      child: SizedBox(
        height: selectionBarHeight,
        child: Row(
          children: [
            const SizedBox(width: 8),
            TextButton(
              onPressed: onToggleAll,
              child: Text(
                all ? cs.deselectAll : cs.selectAll,
                style: const TextStyle(fontSize: 16),
              ),
            ),
            const Spacer(),
            for (final action in actions)
              if (action == SelectionAction.more)
                _MoreButton(
                  items: moreItems,
                  enabled: enabled,
                  looksEnabled: moreLooksEnabled ?? enabled,
                  color: moreColor,
                  onSelected: onMore,
                )
              else
                _ActionButton(
                  action: action,
                  onPressed: enabled ? () => onAction(action) : null,
                ),
            const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.action, required this.onPressed});

  final SelectionAction action;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final (label, icon) = switch (action) {
      SelectionAction.date => (
        cs.a11ySelectionDate,
        Icons.calendar_month_outlined,
      ),
      SelectionAction.move => (
        cs.a11ySelectionMove,
        Icons.drive_file_move_outlined,
      ),
      SelectionAction.delete => (cs.a11ySelectionDelete, Icons.delete_outline),
      SelectionAction.more => throw ArgumentError.value(action),
    };
    return Semantics(
      container: true,
      button: true,
      enabled: onPressed != null,
      label: label,
      onTap: onPressed,
      excludeSemantics: true,
      child: IconButton(
        icon: Icon(icon),
        color: popupTextColor,
        onPressed: onPressed,
      ),
    );
  }
}

class _MoreButton extends StatelessWidget {
  const _MoreButton({
    required this.items,
    required this.enabled,
    required this.looksEnabled,
    required this.color,
    required this.onSelected,
  });

  final List<SelectionMoreItem> items;
  final bool enabled;
  final bool looksEnabled;
  final Color color;
  final ValueChanged<SelectionMoreItem> onSelected;

  static (String, IconData) _look(SelectionMoreItem item) => switch (item) {
    SelectionMoreItem.complete => (cs.moreComplete, Icons.check_box_outlined),
    SelectionMoreItem.reopen => (cs.moreReopen, Icons.undo),
    SelectionMoreItem.completedAt => (cs.moreCompletedAt, Icons.schedule),
    SelectionMoreItem.priority => (cs.morePriority, Icons.flag_outlined),
    SelectionMoreItem.tags => (cs.moreTags, Icons.sell_outlined),
    SelectionMoreItem.restore => (cs.moreRestore, Icons.undo),
    SelectionMoreItem.purge => (cs.morePurge, Icons.delete_forever_outlined),
  };

  Future<void> _open(BuildContext context) async {
    final button = context.findRenderObject()! as RenderBox;
    final overlay =
        Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
    final origin = button.localToGlobal(Offset.zero, ancestor: overlay);
    final picked = await showMenu<SelectionMoreItem>(
      context: context,
      // 단추 위로 펼친다 (`6-12d`).
      position: RelativeRect.fromLTRB(
        origin.dx,
        origin.dy - items.length * kMinInteractiveDimension - 32,
        overlay.size.width - origin.dx - button.size.width,
        0,
      ),
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      constraints: const BoxConstraints(minWidth: 188),
      items: [
        for (final item in items)
          PopupMenuItem<SelectionMoreItem>(
            value: item,
            enabled: enabled,
            child: Row(
              children: [
                Icon(
                  _look(item).$2,
                  size: 20,
                  color: looksEnabled
                      ? popupTextColor
                      : popupTextColor.withValues(alpha: 0.38),
                ),
                const SizedBox(width: 14),
                Text(
                  _look(item).$1,
                  style: TextStyle(
                    fontSize: 16,
                    // 누를 수 없어도 진하게 보이는 때는 색을 직접 정한다.
                    color: looksEnabled ? popupTextColor : null,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
    if (picked != null) {
      onSelected(picked);
    }
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: cs.a11ySelectionMore,
    onTap: () => _open(context),
    excludeSemantics: true,
    child: IconButton(
      icon: const Icon(Icons.more_vert),
      color: color,
      onPressed: () => _open(context),
    ),
  );
}
