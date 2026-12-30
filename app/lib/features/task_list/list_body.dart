import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../../app/screen_strings.dart' as str;
import '../../core/rules/list_rules/list_rules.dart';
import '../../core/rules/selection/selection.dart';
import '../../core/rules/swipe/swipe_judge.dart';
import '../common/swipe_row.dart';
import '../quick_date/date_strings.dart' show timeText;
import 'task_row.dart';

/// 행 오른쪽 날짜 글자에 쓰는 문구 (`screen_strings.dart` 한 곳).
const RowDateTexts rowDateTexts = RowDateTexts(
  today: str.rowDateToday,
  tomorrow: str.rowDateTomorrow,
  other: str.rowDateOther,
  time: timeText,
);

/// 묶음 머리글 글자에 쓰는 문구 (`screen_strings.dart` 한 곳).
final HeaderTexts headerTexts = HeaderTexts(
  weekdayName: str.weekdayShortName,
  today: str.groupHeaderToday,
  tomorrow: str.groupHeaderTomorrow,
  priorityName: (step) => str.priorityGroupNames[step] ?? '',
);

/// 목록 화면의 몸통: [ListViewModel] 의 구간들을 흰 카드로 그린다 (`03-inbox`·`05-next7`). 머리글이 있는 구간은 카드 안에 머리글·개수·∨ 가 있다.
/// 접은 구간(머리글의 ∨)은 줄이 숨는다. 접힘은 이 화면의 상태일 뿐 저장하지 않는다.
class TaskListBody extends StatefulWidget {
  const TaskListBody({
    super.key,
    required this.view,
    required this.today,
    required this.showListStrip,
    required this.onToggleFold,
    this.onReorder,
    this.onComplete,
    this.onBlockedComplete,
    this.onOpen,
    this.onSwipe,
    this.onEnterSelection,
    this.footer,
  });

  final ListViewModel view;

  /// 앱 시간대의 오늘 0시 (머리글 글자를 정한다).
  final DateTime today;

  final bool showListStrip;

  final void Function(ViewRow row) onToggleFold;

  /// 체크 상자를 눌렀다 (열린 할 일 줄).
  final void Function(ViewRow row)? onComplete;

  /// 열린 반복 할 일의 체크 상자를 눌렀다.
  final VoidCallback? onBlockedComplete;

  /// 행의 제목 영역을 눌러 상세를 연다 (할 일 행만, 체크리스트 항목 행은 열지 않는다).
  final void Function(ViewRow row)? onOpen;

  /// 행을 밀어 나온 단추·마우스 올림 단추를 눌렀거나 끝까지 밀었다 (할 일 행만). 「날짜」는 창이 닫힐 때 끝나는 Future 를 돌려준다.
  /// 반복 할 일의 「완료」도 여기로 온다: 받는 쪽이 막는다.
  final FutureOr<void> Function(ViewRow row, SwipeButton button)? onSwipe;

  /// 할 일 줄을 길게 눌렀다 떼거나 오른쪽 클릭했다 (§4.10, ITEM-193). 누른 채 움직이면 부르지 않는다 (결A10).
  final void Function(ViewRow row)? onEnterSelection;

  /// 목록 맨 아래에 붙는 것 (완료 칸). 같은 스크롤 안에 있다.
  final Widget? footer;

  /// 길게 눌러 끌어 순서를 바꿀 수 있는 보기(기본함·일반 목록, 사용자 설정 정렬, 그룹 없음)에서만 넘긴다 (ITEM-137, K4).
  /// 놓으면 끌린 할 일의 ID 와 놓은 뒤 같은 단계 줄들의 할 일 ID(위에서 아래 순서)를 알린다.
  final void Function(String movedId, List<String> siblingIdsInNewOrder)?
  onReorder;

  @override
  State<TaskListBody> createState() => _TaskListBodyState();
}

/// 카드 안의 한 줄 종류.
sealed class _Item {
  const _Item();
}

class _HeaderItem extends _Item {
  const _HeaderItem(this.section, this.text);

  final ViewSection section;
  final String text;
}

class _RowItem extends _Item {
  const _RowItem(this.row);

  final ViewRow row;
}

class _GapItem extends _Item {
  const _GapItem();
}

class _TaskListBodyState extends State<TaskListBody> {
  /// 접은 구간의 머리글 열쇠.
  final Set<String> _collapsed = {};

  /// 한 번에 한 줄만 단추가 열려 있게.
  final SwipeRowGroup _swipeGroup = SwipeRowGroup();

  /// 끌어 놓은 직후 로컬 데이터가 돌아오기 전까지 보이는 순서 (단계 열쇠 → 줄 열쇠 순서). 화면 데이터가 바뀌면 지운다.
  final Map<String, List<String>> _dropped = {};

  /// 끌기 목록에서 누른 자리와 거기서 가장 멀리 움직인 거리.
  Offset _pressAt = Offset.zero;
  double _travel = 0;
  int? _draggedFrom;

  @override
  void dispose() {
    _swipeGroup.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(TaskListBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.view, widget.view)) {
      _dropped.clear();
    }
  }

  void _toggle(String key) => setState(() {
    if (!_collapsed.remove(key)) {
      _collapsed.add(key);
    }
  });

  /// 카드 한 장의 줄들: [(줄, 카드 안 위치)].
  List<(_Item, bool first, bool last)> _flatten() {
    final out = <(_Item, bool, bool)>[];
    var firstCard = true;
    for (final section in widget.view.sections) {
      if (section.rows.isEmpty && section.header == null) {
        continue;
      }
      if (!firstCard) {
        out.add((const _GapItem(), false, false));
      }
      firstCard = false;
      final header = section.header;
      final folded = header != null && _collapsed.contains(header.key);
      final items = <_Item>[
        if (header != null)
          _HeaderItem(
            section,
            sectionHeaderText(header, headerTexts, today: widget.today),
          ),
        if (!folded)
          for (final row in section.rows) _RowItem(row),
      ];
      for (var i = 0; i < items.length; i++) {
        out.add((items[i], i == 0, i == items.length - 1));
      }
    }
    return out;
  }

  /// 끌기가 켜진 모양인가: 끌 수 있는 보기이고 머리글 없는 한 구간이다.
  bool get _reorderMode =>
      widget.onReorder != null &&
      widget.view.sections.length == 1 &&
      widget.view.sections.first.header == null;

  /// 줄 한 개 (카드 안 내용): 제목 노드와 단추 노드가 하나로 합쳐지지 않게 행을 경계로 둔다.
  Widget _rowWidget(ViewRow row) {
    final task = row.task;
    Widget tile(
      Widget? hover, [
      Map<CustomSemanticsAction, VoidCallback>? actions,
    ]) => TaskRowTile(
      key: ValueKey(row.key),
      row: row,
      showListStrip: widget.showListStrip,
      hover: hover,
      semanticsActions: actions,
      onToggleFold: () => widget.onToggleFold(row),
      onComplete: widget.onComplete == null ? null : () => widget.onComplete!(row),
      onBlockedComplete: widget.onBlockedComplete,
      onOpen: widget.onOpen == null || task == null ? null : () => widget.onOpen!(row),
    );
    final swipe = widget.onSwipe;
    final enter = widget.onEnterSelection;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: swipe == null || task == null
          ? tile(null)
          : SwipeRow(
              taskId: task.id,
              title: task.title,
              pinned: task.pinned,
              // 방금 완료해 잠깐 남은 줄은 다시 밀지 못한다.
              enabled: !task.completing,
              canComplete: !task.isNote && task.status == 0,
              hidesOnComplete: !task.hasRepeat,
              group: _swipeGroup,
              onVibrate: () => unawaited(HapticFeedback.vibrate()),
              onAction: (button) => swipe(row, button),
              onEnterSelection: enter == null ? null : () => enter(row),
              longPressEnters: !_reorderMode,
              builder: (_, hover, actions) => tile(hover, actions),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_reorderMode) {
      return _buildReorder(context);
    }
    final items = _flatten();
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      itemCount: items.length + (widget.footer == null ? 0 : 1),
      itemBuilder: (context, index) {
        if (index == items.length) {
          return Padding(padding: EdgeInsets.only(top: items.isEmpty ? 0 : 12), child: widget.footer);
        }
        final (item, first, last) = items[index];
        final radius = BorderRadius.vertical(
          top: first ? const Radius.circular(16) : Radius.zero,
          bottom: last ? const Radius.circular(16) : Radius.zero,
        );
        return switch (item) {
          _GapItem() => const SizedBox(height: 12),
          _HeaderItem(:final section, :final text) => _Card(
            radius: radius,
            child: SectionHeaderTile(
              text: text,
              count: section.count,
              collapsed: _collapsed.contains(section.header!.key),
              onToggle: () => _toggle(section.header!.key),
            ),
          ),
          _RowItem(:final row) => _Card(
            radius: radius,
            // 제목 노드와 단추 노드가 하나로 합쳐지지 않게 행을 경계로 둔다.
            child: _rowWidget(row),
          ),
        };
      },
    );
  }
  // ── 길게 눌러 끌기 (ITEM-137, K4) ─────────────────────────────────

  /// [blocks] 를 끌어 놓은 직후의 순서([_dropped])대로 놓는다. 줄이 바뀌었으면(저장된 데이터가 돌아왔거나 줄이 늘고 줄었으면) 원래 순서다.
  List<ViewBlock> _arranged(String level, List<ViewBlock> blocks) {
    final order = _dropped[level];
    if (order == null || order.length != blocks.length) {
      return blocks;
    }
    final byKey = {for (final b in blocks) b.row.key: b};
    if (order.any((k) => !byKey.containsKey(k))) {
      return blocks;
    }
    return [for (final k in order) byKey[k]!];
  }

  /// [newIndex] 는 끌린 줄을 뺀 뒤의 놓을 자리다 (`onReorderItem`).
  void _drop(String level, List<ViewBlock> blocks, int oldIndex, int newIndex) {
    final target = newIndex;
    if (target == oldIndex) {
      return;
    }
    final next = [...blocks];
    final moved = next.removeAt(oldIndex);
    next.insert(target, moved);
    final ids = [for (final b in next) b.row.task?.id];
    if (ids.any((id) => id == null)) {
      return;
    }
    setState(() => _dropped[level] = [for (final b in next) b.row.key]);
    widget.onReorder!(moved.row.task!.id, [for (final id in ids) id!]);
  }

  Widget _buildReorder(BuildContext context) {
    final blocks = viewBlocksOf(widget.view.sections.first.rows);
    final list = _level(
      level: 'root',
      blocks: blocks,
      root: true,
      footer: widget.footer == null ? null : Padding(padding: const EdgeInsets.only(top: 12), child: widget.footer),
    );
    return Listener(
      onPointerDown: (event) {
        _pressAt = event.position;
        _travel = 0;
      },
      onPointerMove: (event) {
        final distance = (event.position - _pressAt).distance;
        if (distance > _travel) {
          _travel = distance;
        }
      },
      child: list,
    );
  }

  /// 같은 단계 줄들의 끌기 목록. 맨 위 단계는 화면 전체가 스크롤이고, 하위 단계는 부모 줄 아래에 펼쳐진다 (스크롤 없음).
  Widget _level({
    required String level,
    required List<ViewBlock> blocks,
    required bool root,
    Widget? footer,
  }) {
    final shown = _arranged(level, blocks);
    return ReorderableListView.builder(
      padding: root ? const EdgeInsets.fromLTRB(16, 8, 16, 96) : EdgeInsets.zero,
      shrinkWrap: !root,
      primary: root ? null : false,
      physics: root ? null : const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      footer: footer,
      itemCount: shown.length,
      onReorderItem: (oldIndex, newIndex) => _drop(level, shown, oldIndex, newIndex),
      // 길게 눌렀다가 움직이지 않고 떼면 끌기가 아니라 선택이다 (결A10).
      onReorderEnd: (index) {
        final enter = widget.onEnterSelection;
        if (enter != null && judgeLongPress(_travel) == LongPressRelease.select) {
          final from = _draggedFrom;
          if (from != null && from < shown.length && shown[from].row.task != null) {
            enter(shown[from].row);
          }
        }
      },
      onReorderStart: (index) => _draggedFrom = index,
      proxyDecorator: (child, index, animation) =>
          Material(color: Colors.white, elevation: 4, borderRadius: BorderRadius.circular(12), child: child),
      itemBuilder: (context, index) {
        final block = shown[index];
        final radius = root
            ? BorderRadius.vertical(
                top: index == 0 ? const Radius.circular(16) : Radius.zero,
                bottom: index == shown.length - 1 ? const Radius.circular(16) : Radius.zero,
              )
            : BorderRadius.zero;
        return KeyedSubtree(
          key: ValueKey('block:${block.row.key}'),
          child: _Card(
            radius: radius,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ReorderableDelayedDragStartListener(
                  index: index,
                  child: _rowWidget(block.row),
                ),
                if (block.children.isNotEmpty)
                  _level(level: block.row.key, blocks: block.children, root: false),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.radius, required this.child});

  final BorderRadius radius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final filled = ColoredBox(color: Colors.white, child: child);
    // 가운데 줄은 모서리를 깎지 않는다 (깎으면 줄 사이에 가는 틈이 보인다).
    return radius == BorderRadius.zero ? filled : ClipRRect(borderRadius: radius, child: filled);
  }
}
