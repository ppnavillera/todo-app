/// 일반·특수·태그·폴더 목록의 선택 모드 (§4.10·§5.11.6·§5.11.7, `6-05`·`6-06`, 6A 계약 A28·A30·A35·결A7).
///
/// 줄 데이터와 동작을 인자로 받는다. 저장·이동 창·빠른 지정·삭제 대기·↶ 는 받는 쪽의 일이다. 상태 규칙은 `core/rules/selection`.
library;

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../app/screen_strings.dart' as str;
import '../../core/rules/list_rules/list_rules.dart';
import '../../core/rules/policies/policies.dart';
import '../../core/rules/selection/selection.dart';
import '../../core/rules/undo/undo_queue.dart' show needsDeleteConfirm;
import '../closed_lists/closed_strings.dart' as cs;
import '../common/confirm_dialogs.dart';
import '../common/row_focus.dart';
import '../common/selection_widgets.dart';
import 'list_body.dart' show headerTexts;
import 'task_row.dart'
    show
        priorityColorOf,
        rowIndentStep,
        ChecklistProgressRing,
        showsProgressRing;

const Color _paleColor = Color(0xFF9A9CA6);
const Color _textColor = Color(0xFF222222);

class TaskSelectionScreen extends StatefulWidget {
  const TaskSelectionScreen({
    super.key,
    required this.sections,
    required this.today,
    required this.onExit,
    required this.onDate,
    required this.onMove,
    required this.onDelete,
    required this.onToggleStatus,
    this.completed = const [],
    this.completedCount,
    this.onLoadMore,
    this.hiddenIds = const {},
    this.initialId,
  });

  /// 목록 구간 (`ListViewModel.sections`).
  final List<ViewSection> sections;

  /// 목록 아래 「완료」 칸에 지금 보이는 줄 (날짜 글자까지 채운 것). 비면 칸이 없다.
  final List<ViewRow> completed;

  /// 「완료」 칸 머리의 개수 (없으면 보이는 줄 수).
  final int? completedCount;

  /// 「완료」 칸의 「더 불러오기」. 더 없으면 null.
  final VoidCallback? onLoadMore;

  /// 앱 시간대의 오늘 0시 (머리글 글자).
  final DateTime today;

  /// 되돌리기 대기 중이라 감출 ID.
  final Set<String> hiddenIds;

  /// 길게 누르거나 오른쪽 클릭한 줄. ⋮ 「선택」으로 들어오면 null (「0 선택됨」).
  final String? initialId;

  /// ← ·뒤로가기, 그리고 동작을 실행한 뒤.
  final VoidCallback onExit;

  /// 빠른 지정·이동 창을 연다. 실행했으면 true (선택 모드 끝), 닫았으면 false (고른 것 유지).
  /// 넘기는 줄은 화면에 보이는 순서이고 겹치지 않는다.
  final Future<bool> Function(List<MenuTaskRow> selected) onDate;
  final Future<bool> Function(List<MenuTaskRow> selected) onMove;

  /// 삭제 대기에 넣는다 (50개 이상의 확인은 여기서 끝냈다).
  final void Function(List<MenuTaskRow> selected) onDelete;

  /// 더보기 「완료」/「취소 완료」: 각각의 상태를 뒤집는다 (`planStatusToggle`).
  final void Function(List<MenuTaskRow> selected) onToggleStatus;

  @override
  State<TaskSelectionScreen> createState() => _TaskSelectionScreenState();
}

class _TaskSelectionScreenState extends State<TaskSelectionScreen> {
  late Selection _selection = const Selection.off().enter(widget.initialId);
  final Set<String> _collapsed = {};
  bool _completedCollapsed = false;
  bool _busy = false;

  static const String _completedKey = 'completed';

  bool _shown(ViewRow row) => !widget.hiddenIds.contains(row.task?.id);

  /// 고를 수 있는 줄의 할 일 ID (체크리스트 항목 줄은 고를 수 없다).
  List<String> _idsOf(Iterable<ViewRow> rows) => [
    for (final r in rows)
      if (r.task != null && _shown(r)) r.task!.id,
  ];

  /// 접은 구간까지 모두.
  Iterable<ViewRow> get _allRows => [
    for (final s in widget.sections) ...s.rows,
    ...widget.completed,
  ];

  List<String> get _visibleIds => [
    for (final s in widget.sections)
      if (s.header == null || !_collapsed.contains(s.header!.key))
        ..._idsOf(s.rows),
    if (!_completedCollapsed) ..._idsOf(widget.completed),
  ];

  List<MenuTaskRow> get _selected {
    final seen = <String>{};
    return [
      for (final r in _allRows)
        if (r.task != null &&
            _shown(r) &&
            _selection.contains(r.task!.id) &&
            seen.add(r.task!.id))
          r.task!,
    ];
  }

  /// 접어서 안 보이게 된 줄은 선택에서 뺀다: 개수와 동작 대상이 보이는 것과 같게. 접은 뒤 머리의 원으로 다시 고를 수 있다.
  void _drop(List<String> ids) {
    for (final id in ids) {
      if (_selection.contains(id)) {
        _selection = _selection.toggle(id);
      }
    }
  }

  void _toggle(String id) => setState(() => _selection = _selection.toggle(id));

  Future<void> _action(SelectionAction action) async {
    if (_busy) {
      return;
    }
    _busy = true;
    try {
      switch (action) {
        case SelectionAction.date:
          if (await widget.onDate(_selected) && mounted) {
            widget.onExit();
          }
        case SelectionAction.move:
          if (await widget.onMove(_selected) && mounted) {
            widget.onExit();
          }
        case SelectionAction.delete:
          await _delete();
        case SelectionAction.more:
          break;
      }
    } finally {
      _busy = false;
    }
  }

  Future<void> _delete() async {
    final count = _selected.length;
    if (needsDeleteConfirm(count)) {
      if (!await confirmBulkDelete(context, count: count) || !mounted) {
        return;
      }
    }
    // 창이 떠 있는 동안 목록에서 빠진 것은 보내지 않는다.
    final rows = _selected;
    if (rows.isNotEmpty) {
      widget.onDelete(rows);
      widget.onExit();
    }
  }

  @override
  Widget build(BuildContext context) {
    _selection = _selection.retain({..._idsOf(_allRows)});
    final visible = _visibleIds;
    final selected = _selected;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          widget.onExit();
        }
      },
      child: Scaffold(
        appBar: SelectionTopBar(count: _selection.count, onEnd: widget.onExit),
        bottomNavigationBar: SelectionBottomBar(
          selection: _selection,
          visibleIds: visible,
          actions: selectionActions(SelectionContext.list),
          moreItems: selectionMoreItems(
            SelectionContext.list,
            selectedStatuses: [for (final t in selected) t.status],
          ),
          onToggleAll: () =>
              setState(() => _selection = _selection.toggleAll(visible)),
          onAction: _action,
          onMore: (_) {
            final rows = _selected;
            if (rows.isNotEmpty) {
              widget.onToggleStatus(rows);
              widget.onExit();
            }
          },
        ),
        body: Semantics(
          container: true,
          explicitChildNodes: true,
          label: cs.a11ySelectionArea,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: _cards(),
          ),
        ),
      ),
    );
  }

  List<Widget> _cards() {
    final cards = <Widget>[];
    void add(List<Widget> children) {
      if (cards.isNotEmpty) {
        cards.add(const SizedBox(height: 12));
      }
      cards.add(
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: ColoredBox(
            color: Colors.white,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      );
    }

    for (final section in widget.sections) {
      final rows = [
        for (final r in section.rows)
          if (_shown(r)) r,
      ];
      final header = section.header;
      if (rows.isEmpty) {
        continue;
      }
      final folded = header != null && _collapsed.contains(header.key);
      add([
        if (header != null)
          _header(
            key: header.key,
            text: sectionHeaderText(header, headerTexts, today: widget.today),
            count: section.count - (section.rows.length - rows.length),
            ids: _idsOf(rows),
            collapsed: folded,
            onFold: () => setState(() {
              if (!_collapsed.remove(header.key)) {
                _collapsed.add(header.key);
                _drop(_idsOf(rows));
              }
            }),
          ),
        if (!folded)
          for (final row in rows) _row(row),
      ]);
    }
    final completed = [
      for (final r in widget.completed)
        if (_shown(r)) r,
    ];
    if (completed.isNotEmpty) {
      add([
        _header(
          key: _completedKey,
          text: cs.completedTitle,
          count: widget.completedCount ?? completed.length,
          ids: _idsOf(completed),
          collapsed: _completedCollapsed,
          pale: true,
          onFold: () => setState(() {
            _completedCollapsed = !_completedCollapsed;
            if (_completedCollapsed) {
              _drop(_idsOf(completed));
            }
          }),
        ),
        if (!_completedCollapsed) ...[
          for (final row in completed) _row(row),
          if (widget.onLoadMore != null)
            Semantics(
              container: true,
              button: true,
              label: str.a11yLoadMore,
              onTap: widget.onLoadMore,
              excludeSemantics: true,
              child: TextButton(
                onPressed: widget.onLoadMore,
                child: const Text(str.completedLoadMore),
              ),
            ),
        ],
      ]);
    }
    return cards;
  }

  /// 묶음 머리: 선택 원·이름·개수·접기 (`6-05` 「완료」).
  Widget _header({
    required String key,
    required String text,
    required int count,
    required List<String> ids,
    required bool collapsed,
    required VoidCallback onFold,
    bool pale = false,
  }) => Padding(
    key: ValueKey('select-header:$key'),
    padding: const EdgeInsets.fromLTRB(16, 0, 4, 0),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Row(
        children: [
          SelectionCircle(
            label: cs.a11ySelectGroup(text),
            selected: _selection.allSelected(ids),
            onTap: () =>
                setState(() => _selection = _selection.toggleGroup(ids)),
          ),
          Expanded(
            child: Semantics(
              container: true,
              header: true,
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: pale ? _paleColor : _textColor,
                ),
              ),
            ),
          ),
          Text(
            '$count',
            style: const TextStyle(fontSize: 15, color: _paleColor),
          ),
          Semantics(
            container: true,
            button: true,
            label: collapsed
                ? str.a11yHeaderExpand(text)
                : str.a11yHeaderCollapse(text),
            onTap: onFold,
            excludeSemantics: true,
            child: SizedBox(
              width: 36,
              height: 48,
              child: InkWell(
                onTap: onFold,
                child: Icon(
                  collapsed ? Icons.expand_less : Icons.expand_more,
                  size: 20,
                  color: const Color(0xFF8B8D96),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  /// 선택 원·제목·오른쪽 날짜와 그림. 완료한 줄은 취소선 없이 옅고, 하위 할 일은 개수 없이 그림만 (`6-05`, A93·A94).
  Widget _row(ViewRow row) {
    final task = row.task;
    final title = task?.title ?? row.checklist?.title ?? '';
    final shown = title.isEmpty ? str.emptyTitleText : title;
    final done = task != null && task.status != 0;
    final icons = <IconData>[
      if (task?.hasRepeat ?? false) Icons.repeat,
      if (row.childCount > 0) Icons.subdirectory_arrow_right,
      if (task?.hasContent ?? false) Icons.article_outlined,
    ];
    return Semantics(
      key: ValueKey('select-row:${row.key}'),
      container: true,
      explicitChildNodes: true,
      child: RowFocus(
        onActivate: task == null ? null : () => _toggle(task.id),
        child: InkWell(
          excludeFromSemantics: true,
          canRequestFocus: false,
          onTap: task == null ? null : () => _toggle(task.id),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16 + row.depth * rowIndentStep,
              0,
              16,
              0,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(
                children: [
                  if (task == null)
                    const SizedBox(width: 30)
                  else
                    SelectionCircle(
                      label: cs.a11ySelectRow(shown),
                      selected: _selection.contains(task.id),
                      ringColor: done ? null : priorityColorOf(task.priority),
                      onTap: () => _toggle(task.id),
                    ),
                  Expanded(
                    child: Semantics(
                      container: true,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Text(
                          shown,
                          style: TextStyle(
                            fontSize: 16,
                            color: done || title.isEmpty
                                ? _paleColor
                                : _textColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (row.dateLabel != null || icons.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (row.dateLabel != null)
                            Text(
                              row.dateLabel!,
                              style: TextStyle(
                                fontSize: 12,
                                color: done
                                    ? _paleColor
                                    : row.dateIsPast
                                    ? const Color(rowDateOverdueColor)
                                    : appPrimaryColor,
                              ),
                            ),
                          if (icons.isNotEmpty)
                            ExcludeSemantics(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (final icon in icons)
                                    Padding(
                                      padding: const EdgeInsets.only(left: 2),
                                      child: Icon(
                                        icon,
                                        size: 14,
                                        color: _paleColor,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  if (task != null && showsProgressRing(task))
                    ChecklistProgressRing(task: task),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
