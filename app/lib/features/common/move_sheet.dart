/// 「이동」 창 (§5.11.11, `18`, 6A 계약 A96): 밀기·선택·상세가 같이 쓴다. 데이터와 「목록 추가」 동작을 인자로 받는다.
/// 로컬 행을 잇는 것은 `task_detail/move_dialog.dart` 다.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../app/layout.dart';
import '../../app/screen_strings.dart' as str;
import '../../core/rules/list_rules/menu_model.dart';
import '../../core/rules/list_rules/move_order.dart';
import '../../core/rules/list_rules/move_target.dart';
import 'labeled_text_field.dart';
import 'task_action_strings.dart' as ts;

/// 고른 목록의 ID 를 돌려준다 (닫으면 null).
///
/// [currentListId] 는 ✓ 가 붙고 고를 수 없는 목록. 여러 목록의 할 일을 한꺼번에 옮길 때는 null.
/// [onAddList] 는 새 목록을 만들어 그 ID 를 돌려준다(취소하면 null). ID 를 받으면 그 목록을 고른 것으로 닫는다. null 이면 줄이 없다.
Future<String?> showMoveSheet(
  BuildContext context, {
  required List<MenuListRow> lists,
  required List<MenuGroupRow> groups,
  required String? currentListId,
  Future<String?> Function()? onAddList,
  Set<String> collapsedGroupIds = const {},
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  barrierColor: popupScrimColor,
  constraints: const BoxConstraints(maxWidth: popupSheetMaxWidth),
  builder: (_) => MoveSheet(
    lists: lists,
    groups: groups,
    currentListId: currentListId,
    onAddList: onAddList,
    collapsedGroupIds: collapsedGroupIds,
  ),
);

/// 창의 몸. 로컬 행을 따라 다시 그리는 쪽(`move_dialog.dart`)은 이것을 바로 쓴다: 접은 폴더와 검색 글은 남는다.
class MoveSheet extends StatefulWidget {
  const MoveSheet({
    super.key,
    required this.lists,
    required this.groups,
    required this.currentListId,
    this.onAddList,
    this.collapsedGroupIds = const {},
  });

  final List<MenuListRow> lists;
  final List<MenuGroupRow> groups;
  final String? currentListId;
  final Future<String?> Function()? onAddList;
  final Set<String> collapsedGroupIds;

  @override
  State<MoveSheet> createState() => _MoveSheetState();
}

class _MoveSheetState extends State<MoveSheet> {
  final _search = TextEditingController();
  late final Set<String> _collapsed = {...widget.collapsedGroupIds};
  bool _adding = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _nameOf(MenuListRow list) => list.isInbox ? str.inboxTitle : list.name;

  Future<void> _add() async {
    if (_adding) {
      return;
    }
    _adding = true;
    final String? id;
    try {
      id = await widget.onAddList!();
    } finally {
      _adding = false;
    }
    if (id != null && mounted) {
      Navigator.of(context).pop(id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    // 자판이 뜨면 그만큼 위로 올리고, 남는 자리를 넘지 않게 줄인다.
    final height = math.min(
      media.size.height * popupMoveSheetHeightFraction,
      media.size.height - media.viewInsets.bottom,
    );
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: Container(
        key: const Key('move-sheet'),
        height: height,
        decoration: const BoxDecoration(
          color: popupSheetBackground,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(popupSheetTopRadius),
          ),
        ),
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          label: str.moveTitle,
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(),
                Container(
                  key: const Key('move-search-box'),
                  margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: popupFieldBackground,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: LabeledTextField(
                    label: str.a11yMoveSearch,
                    hint: str.moveSearchHint,
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
                Expanded(child: _card()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    void close() => Navigator.of(context).pop();
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 12, 16, 4),
      child: Row(
        children: [
          Semantics(
            label: str.a11yMoveClose,
            button: true,
            onTap: close,
            excludeSemantics: true,
            child: IconButton(
              icon: const Icon(Icons.close, color: popupTextColor),
              onPressed: close,
            ),
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              str.moveTitle,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: popupTextColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card() {
    final query = _search.text.trim().toLowerCase();
    final nodes = moveNodes(
      lists: widget.lists,
      groups: widget.groups,
      matches: query.isEmpty
          ? null
          : (l) => _nameOf(l).toLowerCase().contains(query),
    );
    final rows = <Widget>[
      for (final node in nodes)
        ...switch (node) {
          MoveListNode(:final list) => [_row(list)],
          // 검색 중에는 접어 둔 폴더도 펼쳐 보인다.
          MoveFolderNode(:final group, :final lists) => [
            _folder(group, _collapsed.contains(group.id) && query.isEmpty),
            if (!_collapsed.contains(group.id) || query.isNotEmpty)
              for (final l in lists) _row(l, indented: true),
          ],
        },
      if (widget.onAddList != null) _addRow(),
    ];
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: rows.isEmpty
          ? const SizedBox.shrink()
          : Container(
              key: const Key('move-card'),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(popupCardRadius),
              ),
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: rows,
                ),
              ),
            ),
    );
  }

  Widget _folder(MenuGroupRow group, bool collapsed) {
    void toggle() => setState(() {
      if (!_collapsed.remove(group.id)) {
        _collapsed.add(group.id);
      }
    });
    return Semantics(
      key: ValueKey('move-folder:${group.id}'),
      container: true,
      button: true,
      label: collapsed
          ? ts.a11yFolderExpand(group.name)
          : ts.a11yFolderCollapse(group.name),
      onTap: toggle,
      excludeSemantics: true,
      child: InkWell(
        onTap: toggle,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              const Icon(Icons.folder_outlined, color: popupIconColor),
              const SizedBox(width: 12),
              Expanded(child: _name(group.name)),
              Icon(
                collapsed ? Icons.chevron_right : Icons.expand_more,
                size: 20,
                color: popupIconColor,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _name(String name, {Color color = popupTextColor}) => Text(
    name,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(fontSize: 16, color: color),
  );

  Widget _row(MenuListRow list, {bool indented = false}) {
    final name = _nameOf(list);
    final current = !canMoveTo(
      currentListId: widget.currentListId,
      targetId: list.id,
    );
    void pick() => Navigator.of(context).pop(list.id);
    return Semantics(
      key: ValueKey('move-list:${list.id}'),
      container: true,
      label: str.a11yMoveChoice(name),
      button: true,
      enabled: !current,
      selected: current,
      onTap: current ? null : pick,
      excludeSemantics: true,
      child: InkWell(
        onTap: current ? null : pick,
        child: Padding(
          padding: EdgeInsets.fromLTRB(indented ? 40 : 16, 12, 16, 12),
          child: Row(
            children: [
              Icon(
                list.isInbox ? Icons.inbox_outlined : Icons.menu,
                color: popupIconColor,
              ),
              const SizedBox(width: 12),
              Expanded(child: _name(name)),
              if (current)
                const Icon(Icons.check, size: 20, color: appPrimaryColor),
            ],
          ),
        ),
      ),
    );
  }

  Widget _addRow() => Semantics(
    container: true,
    button: true,
    label: ts.a11yMoveAddList,
    onTap: _add,
    excludeSemantics: true,
    child: InkWell(
      onTap: _add,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            const Icon(Icons.add, color: appPrimaryColor),
            const SizedBox(width: 12),
            Expanded(child: _name(ts.moveAddList, color: appPrimaryColor)),
          ],
        ),
      ),
    ),
  );
}
