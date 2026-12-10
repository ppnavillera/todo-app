import 'package:flutter/material.dart';

import '../../app/screen_strings.dart' as str;
import '../../core/rules/list_rules/list_rules.dart';
import 'task_row.dart';

/// 행 오른쪽 날짜 글자에 쓰는 문구 (`screen_strings.dart` 한 곳).
const RowDateTexts rowDateTexts = RowDateTexts(
  today: str.rowDateToday,
  tomorrow: str.rowDateTomorrow,
  other: str.rowDateOther,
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
    required this.trailingOf,
    required this.onToggleFold,
  });

  final ListViewModel view;

  /// 앱 시간대의 오늘 0시 (머리글 글자를 정한다).
  final DateTime today;

  final bool showListStrip;

  /// 행 오른쪽 끝의 임시 단추들. 체크리스트 항목 줄에는 단추가 없다.
  final Widget Function(ViewRow row) trailingOf;
  final void Function(ViewRow row) onToggleFold;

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

  @override
  Widget build(BuildContext context) {
    final items = _flatten();
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      itemCount: items.length,
      itemBuilder: (context, index) {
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
            child: Semantics(
              container: true,
              explicitChildNodes: true,
              child: TaskRowTile(
                key: ValueKey(row.key),
                row: row,
                showListStrip: widget.showListStrip,
                trailing: widget.trailingOf(row),
                onToggleFold: () => widget.onToggleFold(row),
              ),
            ),
          ),
        };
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
