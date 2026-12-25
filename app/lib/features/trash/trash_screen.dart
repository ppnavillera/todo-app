/// 휴지통 화면 (§5.11.8, F9 3·4, `6-11`~`6-18`). 데이터와 동작을 인자로 받는다. 플랫폼·저장소를 모른다.
///
/// 목록·영구 삭제의 저장, 보내기 전 확인, 저장소 파일 지우기는 연결하는 쪽의 일이다.
library;

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../app/screen_strings.dart' as str;
import '../../core/rules/list_rules/menu_model.dart';
import '../../core/rules/policies/policies.dart';
import '../../core/rules/selection/selection.dart';
import '../../core/rules/trash/restore_plan.dart';
import '../../core/rules/trash/trash_list.dart';
import '../closed_lists/closed_strings.dart' as cs;
import '../common/confirm_dialogs.dart';
import '../common/load_more_sentinel.dart';
import '../common/overflow_menu.dart';
import '../common/screen_notices.dart';
import '../common/selection_widgets.dart';
import 'trash_row.dart';

/// `6-12c`·`6-12d` 에서 읽은 휴지통 선택의 ⋮ 색.
const Color _selectionMoreColor = Color(0xFF838383);

class TrashScreen extends StatefulWidget {
  const TrashScreen({
    super.key,
    required this.tasks,
    required this.lists,
    required this.onRestore,
    required this.onPurge,
    this.hiddenIds = const {},
    this.onOpenList,
    this.onOpenMenu,
  });

  /// 할 일 전체 (휴지통인 것만 골라 보인다).
  final List<MenuTaskRow> tasks;
  final List<MenuListRow> lists;

  /// 되돌리기 대기 중이라 감출 ID.
  final Set<String> hiddenIds;

  /// 복원한다. [RestorePlan.restoreIds] 는 비어 있지 않다.
  final ValueChanged<RestorePlan> onRestore;

  /// 확인 창에서 확인한 영구 삭제·비우기의 ID.
  final ValueChanged<Set<String>> onPurge;

  /// 복원 안내를 눌렀다 (목록이 하나일 때).
  final ValueChanged<String>? onOpenList;
  final VoidCallback? onOpenMenu;

  @override
  State<TrashScreen> createState() => _TrashScreenState();
}

class _TrashScreenState extends State<TrashScreen> {
  final _notices = ScreenNotices();
  Selection _selection = const Selection.off();
  int _limit = trashPageSize;

  @override
  void dispose() {
    _notices.dispose();
    super.dispose();
  }

  List<MenuTaskRow> get _rows =>
      trashRows(widget.tasks, hiddenIds: widget.hiddenIds);

  void _endSelection() => setState(() => _selection = const Selection.off());

  String _listName(String id) {
    for (final l in widget.lists) {
      if (l.id == id) {
        return l.isInbox ? str.inboxTitle : l.name;
      }
    }
    return str.inboxTitle;
  }

  void _restore(Set<String> ids) {
    final plan = planRestore(
      chosen: ids,
      tasks: widget.tasks,
      lists: widget.lists,
    );
    if (plan.restoreIds.isNotEmpty) {
      widget.onRestore(plan);
      final single = plan.singleListId;
      final open = widget.onOpenList;
      _notices.showCard(
        NoticeCard(
          single == null
              ? cs.restoredToOriginalLists
              : cs.restoredToList(_listName(single)),
          onTap: single != null && open != null && restoreNoticeOpensList
              ? () => open(single)
              : null,
        ),
      );
    }
    if (plan.hasBlocked) {
      _notices.showToast(cs.restoreBlockedNotice(isNote: plan.blockedIsNote));
    }
    _endSelection();
  }

  Future<void> _purge(Set<String> ids) async {
    final chosen = _rows.where((r) => ids.contains(r.id)).toList();
    if (chosen.isEmpty) {
      return;
    }
    final confirmed = await confirmPurge(
      context,
      count: chosen.length,
      note: chosen.length == 1 && chosen.single.isNote,
    );
    if (!confirmed || !mounted) {
      return;
    }
    // 창이 떠 있는 동안 휴지통에서 빠진 것(복원 등)은 보내지 않는다.
    final still = {
      for (final r in _rows)
        if (ids.contains(r.id)) r.id,
    };
    if (still.isNotEmpty) {
      widget.onPurge(still);
    }
    _endSelection();
  }

  Future<void> _empty() async {
    if (!await confirmEmptyTrash(context) || !mounted) {
      return;
    }
    // 결B6: 확인한 순간의 휴지통 ID 전부(아직 안 읽은 줄 포함, 대기 중 제외).
    final ids = {for (final r in _rows) r.id};
    if (ids.isNotEmpty) {
      widget.onPurge(ids);
    }
  }

  PreferredSizeWidget _appBar(bool hasRows) => AppBar(
    automaticallyImplyLeading: false,
    titleSpacing: widget.onOpenMenu == null ? null : 0,
    leading: widget.onOpenMenu == null
        ? null
        : Semantics(
            container: true,
            button: true,
            label: str.a11yMenuOpen,
            onTap: widget.onOpenMenu,
            excludeSemantics: true,
            child: IconButton(
              icon: const Icon(Icons.menu, color: popupTextColor),
              onPressed: widget.onOpenMenu,
            ),
          ),
    title: const Text(
      cs.trashTitle,
      style: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: popupTextColor,
      ),
    ),
    actions: [
      OverflowMenuButton(
        label: str.a11yListOptions,
        entries: [
          OverflowEntry(
            text: cs.menuSelect,
            icon: Icons.checklist,
            enabled: hasRows,
            onTap: () => setState(() => _selection = _selection.enter()),
          ),
          OverflowEntry(
            text: cs.menuEmptyTrash,
            icon: Icons.cleaning_services_outlined,
            enabled: hasRows,
            onTap: _empty,
          ),
        ],
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    _selection = _selection.retain({for (final r in rows) r.id});
    final visible = rows.take(_limit).toList();
    final visibleIds = [for (final r in visible) r.id];
    final selecting = _selection.active;
    return PopScope(
      canPop: !selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _endSelection();
        }
      },
      child: Scaffold(
        appBar: selecting
            ? SelectionTopBar(count: _selection.count, onEnd: _endSelection)
            : _appBar(rows.isNotEmpty),
        bottomNavigationBar: selecting
            ? SelectionBottomBar(
                selection: _selection,
                visibleIds: visibleIds,
                actions: selectionActions(SelectionContext.trash),
                moreItems: selectionMoreItems(SelectionContext.trash),
                moreColor: _selectionMoreColor,
                moreLooksEnabled: selectionMoreLooksEnabled(
                  SelectionContext.trash,
                  _selection,
                ),
                onToggleAll: () => setState(
                  () => _selection = _selection.toggleAll(visibleIds),
                ),
                onAction: (_) {},
                onMore: (item) {
                  if (item == SelectionMoreItem.restore) {
                    _restore(_selection.ids);
                  } else {
                    _purge(_selection.ids);
                  }
                },
              )
            : null,
        body: Semantics(
          container: selecting,
          explicitChildNodes: selecting,
          label: selecting ? cs.a11ySelectionArea : null,
          child: Stack(
            children: [
              if (rows.isEmpty)
                const Positioned.fill(child: _EmptyTrash())
              else
                _list(visible, rows.length > _limit),
              NoticeLayer(notices: _notices),
            ],
          ),
        ),
      ),
    );
  }

  Widget _list(List<MenuTaskRow> visible, bool hasMore) => ListView.builder(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
    itemCount: visible.length + (hasMore ? 1 : 0),
    itemBuilder: (context, index) {
      if (index == visible.length) {
        return LoadMoreSentinel(
          key: ValueKey('trash-more:$_limit'),
          onVisible: () => setState(() => _limit += trashPageSize),
        );
      }
      final row = visible[index];
      // 한 장의 흰 카드처럼 보이게 처음과 끝 줄만 둥글게 한다 (`6-11`).
      final radius = BorderRadius.vertical(
        top: index == 0 ? const Radius.circular(16) : Radius.zero,
        bottom: index == visible.length - 1 && !hasMore
            ? const Radius.circular(16)
            : Radius.zero,
      );
      return Padding(
        key: ValueKey('trash:${row.id}'),
        padding: EdgeInsets.zero,
        child: ClipRRect(
          borderRadius: radius,
          child: ColoredBox(
            color: Colors.white,
            child: Padding(
              // 카드 위아래 1dp (`6-11` 의 한 줄 카드 높이 46).
              padding: EdgeInsets.only(
                top: index == 0 ? 1 : 0,
                bottom: index == visible.length - 1 && !hasMore ? 1 : 0,
              ),
              child: TrashRow(
                title: row.title,
                isNote: row.isNote,
                selecting: _selection.active,
                selected: _selection.contains(row.id),
                onToggleSelect: () =>
                    setState(() => _selection = _selection.toggle(row.id)),
                onCheck: () => _notices.showToast(
                  row.isNote ? cs.blockTrashNote : cs.blockTrashTask,
                ),
                onRestore: () => _restore({row.id}),
                onPurge: () => _purge({row.id}),
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// `6-18`. 그림은 원본 것을 베끼지 않고 Material 아이콘으로 새로 둔다.
class _EmptyTrash extends StatelessWidget {
  const _EmptyTrash();

  @override
  Widget build(BuildContext context) => const Center(
    child: Padding(
      padding: EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Icon(
              Icons.delete_outline,
              size: 96,
              color: Color(0xFFC5C9D6),
            ),
          ),
          SizedBox(height: 24),
          Text(
            cs.trashEmptyHeadline,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: popupTextColor,
            ),
          ),
          SizedBox(height: 8),
          Text(
            cs.trashEmptyBody,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: Color(0xFF9A9CA6)),
          ),
        ],
      ),
    ),
  );
}
