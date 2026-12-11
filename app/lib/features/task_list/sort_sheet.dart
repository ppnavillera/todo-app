import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../app/layout.dart';
import '../../app/screen_strings.dart' as str;
import '../../core/rules/list_rules/list_rules.dart';
import '../menu/menu_data.dart';

/// 정렬·그룹 칩의 글자. 일반 목록은 캡처 `09b-sort-panel` 글자 그대로(「우선 순위」는 띄어 쓰고 「제목」)이고,
/// 캡처가 없는 특수·태그·폴더 보기는 spec §5.11.9 [확인] 낱말(「우선순위」·「사전순」, 마감일은 「날짜」로 통일)이다.
/// 「목록」 칩만 캡처가 없어 임시다 (`[임시, Q84]`).
String sortChipName(SortKey key, SortViewKind kind) {
  final general = kind == SortViewKind.list;
  return switch (key) {
    SortKey.customOrder => str.chipCustom,
    SortKey.dueDate || SortKey.startDate => str.chipDate,
    SortKey.createdAt => str.chipCreated,
    SortKey.modifiedAt => str.chipModified,
    SortKey.title => general ? str.chipTitle : str.chipSpecialTitle,
    SortKey.tag => str.chipTag,
    SortKey.priority => general ? str.chipPriority : str.chipSpecialPriority,
    SortKey.none => str.chipNone,
    SortKey.list => str.chipList,
    _ => key.name,
  };
}

/// 「그룹 및 정렬」 창 (spec §5.11.9, 4A-2 계약 단계 3, 캡처 `09b-sort-panel`).
/// 좁은 화면(폭 600 미만)은 아래에서 올라오는 창, 넓은 화면은 가운데 창이다. 「관리 ›」는 만들지 않는다.
///
/// 칩을 누르면 바로 저장하고(로컬 먼저), 창은 열려 있다. 저장하는 곳은 [onChange] 를 받는 쪽이 정한다.
/// 창 안의 선택 표시는 [model] 이 바뀔 때마다 다시 읽고, 저장이 로컬 데이터에 돌아오기 전에는 방금 누른 값으로 보인다.
Future<void> showSortPanel(
  BuildContext context, {
  required MenuModel model,
  required MenuTarget target,
  required bool wide,
  required Future<void> Function(ListViewSettings next) onChange,
}) {
  Widget panel() =>
      _SortPanel(model: model, target: target, onChange: onChange);
  if (wide) {
    return showDialog<void>(
      context: context,
      barrierColor: sortPanelScrimColor,
      builder: (_) => Dialog(
        backgroundColor: _panelColor,
        insetPadding: const EdgeInsets.all(24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: quickAddDialogWidth),
          child: panel(),
        ),
      ),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    barrierColor: sortPanelScrimColor,
    isScrollControlled: true,
    showDragHandle: false,
    backgroundColor: _panelColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => panel(),
  );
}

const Color _panelColor = Color(0xFFF7F7F7);
const Color _chipColor = Color(0xFFEAEAEC);
const Color _chipTextColor = Color(0xFF6E6F78);
const Color _titleColor = Color(0xFF9A9CA6);

class _SortPanel extends StatefulWidget {
  const _SortPanel({
    required this.model,
    required this.target,
    required this.onChange,
  });

  final MenuModel model;
  final MenuTarget target;
  final Future<void> Function(ListViewSettings next) onChange;

  @override
  State<_SortPanel> createState() => _SortPanelState();
}

class _SortPanelState extends State<_SortPanel> {
  /// 방금 누른 값. 로컬 데이터가 이 값으로 돌아오면 지운다 (돌아오기 전에 다시 누르면 이 값에서 이어 바뀐다).
  ListViewSettings? _pending;

  Future<void> _apply(ListViewSettings next) async {
    setState(() => _pending = next);
    try {
      await widget.onChange(next);
    } on Object {
      if (mounted) {
        setState(() => _pending = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final kind = sortViewKindOf(widget.target);
    final groups = groupChoicesFor(kind);
    final sorts = sortChoicesFor(kind);
    return ListenableBuilder(
      listenable: widget.model,
      builder: (context, _) {
        final stored = viewSettingsOf(widget.target, widget.model.inputs);
        if (_pending == stored) {
          _pending = null;
        }
        final current = _pending ?? stored;
        return Semantics(
          label: str.a11yGroupAndSort,
          container: true,
          explicitChildNodes: true,
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const _SectionTitle(str.sortPanelGroupTitle),
                  const SizedBox(height: 12),
                  _ChipGrid(
                    chips: [
                      for (final key in groups)
                        _ChipSpec(
                          chipKey: Key('group-chip-${key.name}'),
                          name: sortChipName(key, kind),
                          label: str.a11yGroupChip(sortChipName(key, kind)),
                          selected: current.chipGroup == key,
                          onTap: () => unawaited(
                            _apply(settingsAfterGroupChip(current, key)),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  const _SectionTitle(str.sortPanelSortTitle),
                  const SizedBox(height: 12),
                  _ChipGrid(
                    chips: [
                      for (final key in sorts) _sortChip(key, current, kind),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// 정렬 칩 한 개. 방향이 있는 칩(우선 순위·날짜·제목)을 고른 상태에서는 ↑/↓ 와 접근성 값(「오름차순」·「내림차순」)이 붙는다 (K3).
  _ChipSpec _sortChip(SortKey key, ListViewSettings current, SortViewKind kind) {
    final selected = current.sort == key;
    final showsDirection = selected && sortChipHasDirection(key);
    return _ChipSpec(
      chipKey: Key('sort-chip-${key.name}'),
      name: sortChipName(key, kind),
      label: str.a11ySortChip(sortChipName(key, kind)),
      selected: selected,
      directionDescending: showsDirection ? current.descending : null,
      onTap: () => unawaited(_apply(settingsAfterSortChip(current, key))),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w500,
        color: _titleColor,
      ),
    ),
  );
}

class _ChipSpec {
  const _ChipSpec({
    required this.chipKey,
    required this.name,
    required this.label,
    required this.selected,
    required this.onTap,
    this.directionDescending,
  });

  final Key chipKey;
  final String name;
  final String label;
  final bool selected;

  /// 방향 표시가 있으면 내림(true)·오름(false), 없으면 null.
  final bool? directionDescending;
  final VoidCallback onTap;
}

/// 칩을 한 줄에 셋씩 놓는 틀 (캡처 `09b`).
class _ChipGrid extends StatelessWidget {
  const _ChipGrid({required this.chips});

  final List<_ChipSpec> chips;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        const gap = 12.0;
        final width = (box.maxWidth - gap * 2) / 3;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final chip in chips)
              SizedBox(
                width: width,
                child: _ChipButton(spec: chip),
              ),
          ],
        );
      },
    );
  }
}

class _ChipButton extends StatelessWidget {
  const _ChipButton({required this.spec});

  final _ChipSpec spec;

  @override
  Widget build(BuildContext context) {
    final descending = spec.directionDescending;
    final textColor = spec.selected ? Colors.white : _chipTextColor;
    return Semantics(
      label: spec.label,
      button: true,
      selected: spec.selected,
      value: descending == null
          ? null
          : (descending ? str.a11yDescending : str.a11yAscending),
      onTap: spec.onTap,
      excludeSemantics: true,
      child: Material(
        key: spec.chipKey,
        color: spec.selected ? appPrimaryColor : _chipColor,
        borderRadius: BorderRadius.circular(28),
        child: InkWell(
          borderRadius: BorderRadius.circular(28),
          onTap: spec.onTap,
          child: SizedBox(
            height: 48,
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      spec.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 16, color: textColor),
                    ),
                  ),
                  if (descending != null) ...[
                    const SizedBox(width: 2),
                    Icon(
                      descending ? Icons.arrow_downward : Icons.arrow_upward,
                      key: Key(descending ? 'dir-desc' : 'dir-asc'),
                      size: 14,
                      color: textColor,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
