/// 「완료」·「계획 취소」 목록 화면 (§5.11.3, F13, `6-08`~`6-10`·`6-20`). 데이터와 동작을 인자로 받는다. 플랫폼·저장소를 모른다.
///
/// 저장(취소 완료·시각·중요도·태그·이동·삭제)은 연결하는 쪽이 한다. 행 밀기는 없다 (결B8).
library;

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../app/screen_strings.dart' as str;
import '../../core/rules/list_rules/completed_filter.dart';
import '../../core/rules/list_rules/completed_groups.dart';
import '../../core/rules/list_rules/group_sections.dart';
import '../../core/rules/list_rules/list_kind.dart';
import '../../core/rules/list_rules/menu_model.dart';
import '../../core/rules/policies/policies.dart';
import '../../core/rules/selection/selection.dart';
import '../../core/rules/time/wall_clock.dart';
import '../../core/rules/undo/undo_queue.dart';
import '../common/confirm_dialogs.dart';
import '../common/load_more_sentinel.dart';
import '../common/overflow_menu.dart';
import '../common/selection_widgets.dart';
import '../quick_date/korean_time_picker.dart';
import '../task_list/list_body.dart' show headerTexts;
import '../task_list/task_row.dart';
import 'bulk_edit_dialogs.dart';
import 'closed_strings.dart' as cs;
import 'filter_sheet.dart';

/// 필터와 선택. 화면 밖(세션)에 두어 다른 화면에 갔다 와도 남는다 (§5.11.3, [completedFilterKeptWhileRunning]).
/// 앱을 다시 켜면 없다.
class ClosedListController extends ChangeNotifier {
  CompletedFilter _filter = const CompletedFilter();
  Selection _selection = const Selection.off();

  CompletedFilter get filter => _filter;
  set filter(CompletedFilter value) {
    _filter = value;
    notifyListeners();
  }

  Selection get selection => _selection;
  set selection(Selection value) {
    _selection = value;
    notifyListeners();
  }

  /// 고른 것마다 마지막으로 본 완료 시각. 화면이 없는 동안 빠졌다가 다시 들어온 것을 알아본다.
  final _closedAt = <String, DateTime?>{};

  /// [rows] (지금 화면의 줄)에 없는 것을 선택에서 **빼고 남긴다** (6B A134). 화면을 그리는 중에도 부르므로 알리지 않는다.
  ///
  /// [reopened] 는 화면이 없다가 다시 열려 처음 맞출 때다. 그때만 완료 시각이 달라진 것(그사이 다시 열었다가 완료한 것)도
  /// 뺀다. 화면이 있는 동안에는 빠지는 것을 바로 보므로, 시각만 바뀐 것은 남긴다. 시각은 [completedAtUtc] 가 있으면 그 값으로
  /// 견준다 (벽시계는 앱 시간대가 바뀌면 모두 달라진다).
  Selection reconcile(
    List<MenuTaskRow> rows, {
    bool reopened = false,
    Map<String, DateTime>? completedAtUtc,
  }) {
    final at = {
      for (final r in rows) r.id: completedAtUtc?[r.id] ?? r.completedAtWall,
    };
    bool changed(String id) =>
        reopened && _closedAt.containsKey(id) && _closedAt[id] != at[id];
    _selection = _selection.retain({
      for (final id in _selection.ids)
        if (at.containsKey(id) && !changed(id)) id,
    });
    _closedAt
      ..clear()
      ..addAll({for (final id in _selection.ids) id: at[id]});
    return _selection;
  }
}

/// 「완료 시각 수정」의 날짜·시각 고르기. 취소면 null. 값은 앱 시간대의 벽시계.
typedef PickDateTime =
    Future<DateTime?> Function(BuildContext context, DateTime now);

Future<DateTime?> pickCompletedAtWithDialogs(
  BuildContext context,
  DateTime now,
) async {
  final today = DateTime(now.year, now.month, now.day);
  final day = await showDatePicker(
    context: context,
    initialDate: today,
    firstDate: DateTime(2000),
    lastDate: today,
  );
  if (day == null || !context.mounted) {
    return null;
  }
  final minute = await pickTimeOfDay(
    context,
    initialMinute: now.hour * 60 + now.minute,
  );
  if (minute == null) {
    return null;
  }
  return DateTime.utc(day.year, day.month, day.day, minute ~/ 60, minute % 60);
}

class ClosedListScreen extends StatefulWidget {
  const ClosedListScreen({
    super.key,
    required this.screen,
    required this.tasks,
    required this.lists,
    required this.now,
    required this.controller,
    required this.onReopen,
    this.groups = const [],
    this.tagNames = const [],
    this.hiddenIds = const {},
    this.completedAtUtc,
    this.weekStart = defaultWeekStartDay,
    this.onOpen,
    this.onOpenMenu,
    this.onMove,
    this.onDelete,
    this.onSetCompletedAt,
    this.onSetPriority,
    this.onAddTags,
    this.pickCompletedAt = pickCompletedAtWithDialogs,
    this.pickRange = pickDateRangeWithMaterial,
  }) : assert(screen == ListScreen.completed || screen == ListScreen.abandoned);

  /// [ListScreen.completed] 또는 [ListScreen.abandoned].
  final ListScreen screen;
  /// null 이면 아직 읽는 중이다. 줄을 그리지 않고 선택도 맞추지 않는다. 읽기 전에 빈 목록을 넘기면 고른 것이 모두 빠진다
  /// (6B A134).
  final List<MenuTaskRow>? tasks;
  final List<MenuListRow> lists;
  final List<MenuGroupRow> groups;

  /// 「태그」 창의 기존 태그 이름.
  final List<String> tagNames;
  final Set<String> hiddenIds;

  /// 할 일 ID → 저장된 완료 시각(UTC). 화면을 다시 열었을 때 그사이 다시 완료한 것을 알아보는 데만 쓴다.
  final Map<String, DateTime>? completedAtUtc;

  /// 앱 시간대의 지금(벽시계).
  final DateTime now;
  final WeekStartDay weekStart;
  final ClosedListController controller;

  /// 체크 상자 또는 더보기 「취소 완료」.
  final ValueChanged<Set<String>> onReopen;
  final ValueChanged<String>? onOpen;
  final VoidCallback? onOpenMenu;

  /// 아래는 완료 목록의 선택 동작.
  ///
  /// 이동 창을 연다. 옮겼으면 true (선택 모드 끝), 닫기만 했으면 false (고른 것 유지).
  final Future<bool> Function(Set<String> ids)? onMove;
  final ValueChanged<Set<String>>? onDelete;
  final void Function(Set<String> ids, DateTime wall)? onSetCompletedAt;
  final void Function(Set<String> ids, int priority)? onSetPriority;
  final void Function(Set<String> ids, List<String> tags)? onAddTags;

  final PickDateTime pickCompletedAt;
  final PickDateRange pickRange;

  @override
  State<ClosedListScreen> createState() => _ClosedListScreenState();
}

sealed class _Item {}

class _HeaderItem extends _Item {
  _HeaderItem(this.section, this.text);
  final CompletedSection section;
  final String text;
}

class _RowItem extends _Item {
  _RowItem(this.row);
  final MenuTaskRow row;
}

class _ClosedListScreenState extends State<ClosedListScreen> {
  int _limit = completedLoadMoreCount;
  final _collapsed = <SectionHeader>{};
  bool _moving = false;

  /// 이 화면에서 아직 선택을 맞추지 않았다.
  bool _reopened = true;

  bool get _completed => widget.screen == ListScreen.completed;

  ClosedListController get _controller => widget.controller;

  List<MenuTaskRow> get _rows => closedListRows(
    widget.screen,
    tasks: widget.tasks ?? const [],
    lists: widget.lists,
    today: widget.now,
    filter: _controller.filter,
    weekStart: widget.weekStart,
    hiddenIds: widget.hiddenIds,
  );

  @override
  void didUpdateWidget(ClosedListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      _reopened = true;
    }
  }

  Selection _reconcile(List<MenuTaskRow> rows) {
    if (widget.tasks == null) {
      return _controller.selection;
    }
    final selection = _controller.reconcile(
      rows,
      reopened: _reopened,
      completedAtUtc: widget.completedAtUtc,
    );
    _reopened = false;
    return selection;
  }

  void _endSelection() => _controller.selection = const Selection.off();

  Future<void> _openFilter() async {
    final picked = await showCompletedFilterSheet(
      context,
      initial: _controller.filter,
      lists: widget.lists,
      groups: widget.groups,
      today: widget.now,
      listsOnly: !_completed,
      weekStart: widget.weekStart,
      pickRange: widget.pickRange,
    );
    if (picked != null && mounted) {
      setState(() => _limit = completedLoadMoreCount);
      _controller.filter = picked;
    }
  }

  /// 옮겼을 때만 선택을 끝낸다. 그 사이 화면을 벗어나도 선택은 [ClosedListController] 에 있으므로 거기서 끝낸다.
  Future<void> _move(Set<String> ids) async {
    final onMove = widget.onMove;
    if (onMove == null || _moving) {
      return;
    }
    _moving = true;
    final controller = _controller;
    try {
      if (await onMove(ids)) {
        controller.selection = const Selection.off();
      }
    } finally {
      _moving = false;
    }
  }

  /// 지금의 줄에서 고른 것. 창이나 메뉴가 떠 있는 동안 빠진 것이 있을 수 있으므로 **부르기 직전에** 다시 읽는다.
  /// 다시 읽는 중이면 비어 있다 (보내지 않고 선택은 남는다).
  Set<String> _currentIds() =>
      widget.tasks == null ? const {} : _reconcile(_rows).ids;

  /// 선택 동작을 하고 선택 모드를 끝낸다. 창에서 취소하면 선택은 그대로다.
  Future<void> _act(SelectionAction action) async {
    var ids = _currentIds();
    if (action == SelectionAction.move) {
      await _move(ids);
      return;
    } else if (action != SelectionAction.delete) {
      return;
    }
    if (needsDeleteConfirm(ids.length)) {
      if (!await confirmBulkDelete(context, count: ids.length) || !mounted) {
        return;
      }
      ids = _currentIds();
    }
    if (ids.isNotEmpty) {
      widget.onDelete?.call(ids);
      _endSelection();
    }
  }

  Future<void> _more(SelectionMoreItem item) async {
    // 더보기 메뉴가 떠 있는 동안 화면이 바뀌었을 수 있다.
    if (!mounted || _currentIds().isEmpty) {
      return;
    }
    final void Function(Set<String> ids) run;
    if (item == SelectionMoreItem.reopen) {
      run = (ids) => widget.onReopen(ids);
    } else if (item == SelectionMoreItem.completedAt) {
      final wall = await widget.pickCompletedAt(context, widget.now);
      if (wall == null) {
        return;
      }
      run = (ids) => widget.onSetCompletedAt?.call(ids, wall);
    } else if (item == SelectionMoreItem.priority) {
      final priority = await showBulkPriorityDialog(context);
      if (priority == null) {
        return;
      }
      run = (ids) => widget.onSetPriority?.call(ids, priority);
    } else if (item == SelectionMoreItem.tags) {
      final tags = await showBulkTagDialog(context, existing: widget.tagNames);
      if (tags == null || tags.isEmpty) {
        return;
      }
      run = (ids) => widget.onAddTags?.call(ids, tags);
    } else {
      return;
    }
    if (!mounted) {
      return;
    }
    final ids = _currentIds();
    if (ids.isNotEmpty) {
      run(ids);
      _endSelection();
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
    title: Text(
      _completed ? cs.completedTitle : cs.abandonedTitle,
      style: const TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: popupTextColor,
      ),
    ),
    actions: [
      OverflowMenuButton(
        label: str.a11yListOptions,
        entries: [
          if (_completed)
            OverflowEntry(
              text: cs.menuSelect,
              icon: Icons.checklist,
              enabled: hasRows,
              onTap: () =>
                  _controller.selection = _controller.selection.enter(),
            ),
          OverflowEntry(
            text: cs.menuFilter,
            icon: Icons.filter_alt_outlined,
            onTap: _openFilter,
          ),
        ],
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) {
      final rows = _rows;
      final selection = _completed ? _reconcile(rows) : const Selection.off();
      final selecting = selection.active;
      final loading = widget.tasks == null;
      final grouped = groupCompleted(rows, limit: _limit);
      final today = startOfDay(widget.now);

      final items = <(_Item, bool first, bool last)>[];
      final visibleIds = <String>[];
      for (final section in grouped.sections) {
        final folded = _collapsed.contains(section.header);
        final card = <_Item>[
          _HeaderItem(
            section,
            sectionHeaderText(section.header, headerTexts, today: today),
          ),
          if (!folded)
            for (final row in section.rows) _RowItem(row),
        ];
        if (!folded) {
          visibleIds.addAll([for (final r in section.rows) r.id]);
        }
        for (var i = 0; i < card.length; i++) {
          items.add((card[i], i == 0, i == card.length - 1));
        }
      }

      return PopScope(
        canPop: !selecting,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) {
            _endSelection();
          }
        },
        child: Scaffold(
          appBar: selecting
              ? SelectionTopBar(count: selection.count, onEnd: _endSelection)
              : _appBar(rows.isNotEmpty),
          bottomNavigationBar: selecting && !loading
              ? SelectionBottomBar(
                  selection: selection,
                  visibleIds: visibleIds,
                  actions: selectionActions(SelectionContext.completed),
                  moreItems: selectionMoreItems(SelectionContext.completed),
                  onToggleAll: () =>
                      _controller.selection = selection.toggleAll(visibleIds),
                  onAction: _act,
                  onMore: _more,
                )
              : null,
          body: Semantics(
            container: selecting,
            explicitChildNodes: selecting,
            label: selecting ? cs.a11ySelectionArea : null,
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount: items.length + (grouped.hasMore ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == items.length) {
                  return LoadMoreSentinel(
                    key: ValueKey('closed-more:$_limit'),
                    onVisible: () =>
                        setState(() => _limit += completedLoadMoreCount),
                  );
                }
                final (item, first, last) = items[index];
                return Padding(
                  key: ValueKey(switch (item) {
                    _HeaderItem(:final text) => 'header:$text',
                    _RowItem(:final row) => 'row:${row.id}',
                  }),
                  padding: EdgeInsets.only(top: first && index > 0 ? 12 : 0),
                  child: ClipRRect(
                    borderRadius: BorderRadius.vertical(
                      top: first ? const Radius.circular(16) : Radius.zero,
                      bottom: last ? const Radius.circular(16) : Radius.zero,
                    ),
                    child: ColoredBox(
                      color: Colors.white,
                      child: switch (item) {
                        _HeaderItem(:final section, :final text) => _header(
                          section,
                          text,
                          selection,
                        ),
                        _RowItem(:final row) => _row(row, selection),
                      },
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
    },
  );

  Widget _header(CompletedSection section, String text, Selection selection) {
    final folded = _collapsed.contains(section.header);
    final ids = [for (final r in section.rows) r.id];
    void toggleFold() => setState(() {
      if (!_collapsed.remove(section.header)) {
        _collapsed.add(section.header);
      }
    });
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            if (selection.active)
              SelectionCircle(
                label: cs.a11ySelectGroup(text),
                // 그 날을 다 읽지 않았으면 읽은 것을 다 골라도 채우지 않는다 (누르면 읽은 것을 고르거나 뺀다).
                selected:
                    ids.length == section.total && selection.allSelected(ids),
                onTap: () => _controller.selection = selection.toggleGroup(ids),
              ),
            Expanded(
              child: Semantics(
                container: true,
                header: true,
                button: true,
                label: cs.a11ySectionHeader(text, section.total),
                onTap: toggleFold,
                excludeSemantics: true,
                child: InkWell(
                  onTap: toggleFold,
                  child: SizedBox(
                    height: 48,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            text,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: popupTextColor,
                            ),
                          ),
                        ),
                        Text(
                          '${section.total}',
                          style: const TextStyle(fontSize: 15, color: _muted),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          folded ? Icons.expand_less : Icons.expand_more,
                          size: 20,
                          color: _muted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(MenuTaskRow row, Selection selection) {
    final title = row.title.isEmpty ? str.emptyTitleText : row.title;
    final open = widget.onOpen;
    final selectable =
        _completed && longPressEntersSelection(SelectionContext.completed);
    void toggle() => _controller.selection = selection.toggle(row.id);
    void enter() => _controller.selection = _controller.selection.enter(row.id);
    final VoidCallback? tap = selection.active
        ? toggle
        : open == null
        ? null
        : () => open(row.id);
    final VoidCallback? long = !selectable || selection.active ? null : enter;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(
          children: [
            if (selection.active)
              SelectionCircle(
                label: cs.a11ySelectRow(title),
                selected: selection.contains(row.id),
                onTap: toggle,
              )
            else if (_completed)
              TaskCheckBox(
                title: title,
                color: _doneBox,
                checked: true,
                completedRow: true,
                onTap: () => widget.onReopen({row.id}),
              )
            else
              _AbandonedBox(
                label: cs.a11yUnabandon(title),
                onTap: () => widget.onReopen({row.id}),
              ),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: tap,
                onLongPress: long,
                onSecondaryTap: long,
                child: Semantics(
                  container: true,
                  label: title,
                  onTap: tap,
                  onLongPress: long,
                  excludeSemantics: true,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      title,
                      style: const TextStyle(fontSize: 16, color: _muted),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// `6-08` 의 완료한 줄: 옅은 글자, 취소선 없음.
  static const Color _muted = Color(0xFF9A9CA6);
  static const Color _doneBox = Color(0xFFDFE0E3);
}

/// 계획 취소한 줄의 상자 (캡처 없음, 새로 정함): 옅은 상자에 ✕.
class _AbandonedBox extends StatelessWidget {
  const _AbandonedBox({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: label,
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
          child: Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              color: _ClosedListScreenState._doneBox,
              borderRadius: BorderRadius.circular(5),
            ),
            child: const Icon(Icons.close, size: 13, color: Colors.white),
          ),
        ),
      ),
    ),
  );
}
