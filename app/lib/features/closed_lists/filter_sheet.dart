/// 「선택 기준/조건」 필터 창 (§5.11.3, F13 1, `6-09`). 「날짜」·「목록」 탭, ✕ 는 버리고 ✓ 는 고른 값을 돌려준다.
/// 계획 취소 목록은 목록 탭만 있다 (§5.11.3 [확인]).
library;

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../app/screen_strings.dart' as str;
import '../../core/rules/list_rules/completed_filter.dart';
import '../../core/rules/list_rules/menu_model.dart';
import '../../core/rules/policies/policies.dart';
import '../../core/rules/time/wall_clock.dart';
import 'closed_strings.dart' as cs;

/// 「사용자 설정」의 기간 고르기. 취소면 null. 날짜는 벽시계 값.
typedef PickDateRange =
    Future<(DateTime, DateTime)?> Function(
      BuildContext context,
      DateTime? from,
      DateTime? to,
      DateTime today,
    );

Future<(DateTime, DateTime)?> pickDateRangeWithMaterial(
  BuildContext context,
  DateTime? from,
  DateTime? to,
  DateTime today,
) async {
  // 창은 기기 시간의 DateTime 을 쓰므로 연·월·일만 옮긴다.
  DateTime local(DateTime d) => DateTime(d.year, d.month, d.day);
  final picked = await showDateRangePicker(
    context: context,
    firstDate: DateTime(2000),
    lastDate: DateTime(2100, 12, 31),
    currentDate: local(today),
    initialDateRange: from == null || to == null
        ? null
        : DateTimeRange(start: local(from), end: local(to)),
  );
  if (picked == null) {
    return null;
  }
  DateTime wall(DateTime d) => DateTime.utc(d.year, d.month, d.day);
  return (wall(picked.start), wall(picked.end));
}

/// 고른 값. 취소·닫기면 null.
Future<CompletedFilter?> showCompletedFilterSheet(
  BuildContext context, {
  required CompletedFilter initial,
  required List<MenuListRow> lists,
  required List<MenuGroupRow> groups,
  required DateTime today,
  bool listsOnly = false,
  WeekStartDay weekStart = defaultWeekStartDay,
  PickDateRange pickRange = pickDateRangeWithMaterial,
}) => showModalBottomSheet<CompletedFilter>(
  context: context,
  isScrollControlled: true,
  barrierColor: popupScrimColor,
  backgroundColor: appPageBackground,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
  ),
  builder: (_) => FractionallySizedBox(
    heightFactor: 0.96,
    child: _FilterSheet(
      initial: initial,
      lists: lists,
      groups: groups,
      today: startOfDay(today),
      listsOnly: listsOnly,
      weekStart: weekStart,
      pickRange: pickRange,
    ),
  ),
);

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({
    required this.initial,
    required this.lists,
    required this.groups,
    required this.today,
    required this.listsOnly,
    required this.weekStart,
    required this.pickRange,
  });

  final CompletedFilter initial;
  final List<MenuListRow> lists;
  final List<MenuGroupRow> groups;
  final DateTime today;
  final bool listsOnly;
  final WeekStartDay weekStart;
  final PickDateRange pickRange;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late bool _listTab = widget.listsOnly;
  late CompletedDateKind _date = widget.initial.date;
  late DateTime? _from = widget.initial.customFrom;
  late DateTime? _to = widget.initial.customTo;
  // 지워졌거나 보관한 목록, 없어진 폴더는 창에 줄이 없어 끌 수 없으므로 초안에서 뺀다. ✓ 를 누르면 풀린다 (✕ 는 그대로).
  late final Set<String> _lists = widget.initial.listIds.intersection({
    for (final l in widget.lists)
      if (!l.isClosed) l.id,
  });
  late final Set<String> _groups = widget.initial.groupIds.intersection({
    for (final g in widget.groups) g.id,
  });

  void _apply() => Navigator.of(context).pop(
    CompletedFilter(
      date: _date,
      customFrom: _from,
      customTo: _to,
      listIds: {..._lists},
      groupIds: {..._groups},
    ),
  );

  Future<void> _pickCustom() async {
    final picked = await widget.pickRange(context, _from, _to, widget.today);
    if (picked != null && mounted) {
      setState(() {
        _date = CompletedDateKind.custom;
        _from = picked.$1;
        _to = picked.$2;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
        child: Row(
          children: [
            _IconAction(
              label: cs.a11yFilterClose,
              icon: Icons.close,
              onTap: () => Navigator.of(context).pop(),
            ),
            const SizedBox(width: 4),
            const Expanded(
              child: Text(
                cs.filterTitle,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: popupTextColor,
                ),
              ),
            ),
            _IconAction(
              label: cs.a11yFilterApply,
              icon: Icons.check,
              onTap: _apply,
            ),
          ],
        ),
      ),
      if (!widget.listsOnly)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _Tab(
                label: cs.a11yDateTab,
                text: cs.filterDateTab,
                selected: !_listTab,
                onTap: () => setState(() => _listTab = false),
              ),
              _Tab(
                label: cs.a11yListTab,
                text: cs.filterListTab,
                selected: _listTab,
                onTap: () => setState(() => _listTab = true),
              ),
            ],
          ),
        ),
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: Column(children: _listTab ? _listRows() : _dateRows()),
          ),
        ),
      ),
    ],
  );

  List<Widget> _dateRows() {
    DayRange range(CompletedDateKind kind) => completedDateRange(
      kind,
      today: widget.today,
      weekStart: widget.weekStart,
    )!;
    final thisWeek = range(CompletedDateKind.thisWeek);
    final lastWeek = range(CompletedDateKind.lastWeek);
    Widget row(
      CompletedDateKind kind,
      IconData icon,
      String text, [
      VoidCallback? onTap,
    ]) => _FilterRow(
      icon: icon,
      text: text,
      checked: _date == kind,
      onTap: onTap ?? () => setState(() => _date = kind),
    );
    return [
      row(CompletedDateKind.all, Icons.layers_outlined, cs.filterAll),
      row(
        CompletedDateKind.thisWeek,
        Icons.date_range_outlined,
        cs.filterThisWeek(thisWeek.firstDay, thisWeek.lastDay),
      ),
      row(
        CompletedDateKind.lastWeek,
        Icons.history,
        cs.filterLastWeek(lastWeek.firstDay, lastWeek.lastDay),
      ),
      row(
        CompletedDateKind.thisMonth,
        Icons.calendar_month_outlined,
        cs.filterThisMonth,
      ),
      row(
        CompletedDateKind.custom,
        Icons.schedule,
        _from == null || _to == null
            ? cs.filterCustom
            : cs.filterCustomRange(_from!, _to!),
        _pickCustom,
      ),
    ];
  }

  /// 기본함, 그다음 폴더와 폴더 밖 목록을 정렬 값 순서로. 보관 목록은 뺀다.
  List<Widget> _listRows() {
    final open = widget.lists.where((l) => !l.isClosed).toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    final folderIds = {for (final g in widget.groups) g.id};
    final top = <(double, Object)>[
      for (final g in widget.groups) (g.sortOrder, g),
      for (final l in open)
        if (!l.isInbox && !folderIds.contains(l.groupId)) (l.sortOrder, l),
    ]..sort((a, b) => a.$1.compareTo(b.$1));

    Widget listRow(MenuListRow l, {List<MenuListRow>? siblings}) {
      final viaFolder = siblings != null && _groups.contains(l.groupId);
      final checked = viaFolder || _lists.contains(l.id);
      return _FilterRow(
        icon: l.isInbox ? Icons.inbox_outlined : Icons.list,
        text: l.isInbox ? str.inboxTitle : l.name,
        indent: siblings == null ? 0 : 24,
        checked: checked,
        onTap: () => setState(() {
          if (viaFolder) {
            // 폴더로 고른 것 가운데 하나를 빼면 나머지를 하나씩 고른 것이 된다.
            _groups.remove(l.groupId);
            _lists.addAll([
              for (final s in siblings)
                if (s.id != l.id) s.id,
            ]);
          } else if (!_lists.remove(l.id)) {
            _lists.add(l.id);
          }
        }),
      );
    }

    return [
      for (final l in open)
        if (l.isInbox) listRow(l),
      for (final (_, entry) in top)
        if (entry is MenuListRow)
          listRow(entry)
        else if (entry is MenuGroupRow) ...[
          _FilterRow(
            icon: Icons.folder_outlined,
            text: entry.name,
            checked: _groups.contains(entry.id),
            onTap: () => setState(() {
              if (!_groups.remove(entry.id)) {
                _groups.add(entry.id);
                _lists.removeAll([
                  for (final l in open)
                    if (l.groupId == entry.id) l.id,
                ]);
              }
            }),
          ),
          for (final l in open)
            if (l.groupId == entry.id)
              listRow(
                l,
                siblings: [
                  for (final s in open)
                    if (s.groupId == entry.id) s,
                ],
              ),
        ],
    ];
  }
}

class _IconAction extends StatelessWidget {
  const _IconAction({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: label,
    onTap: onTap,
    excludeSemantics: true,
    child: IconButton(
      icon: Icon(icon, color: popupTextColor),
      onPressed: onTap,
    ),
  );
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.label,
    required this.text,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String text;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    selected: selected,
    label: label,
    onTap: onTap,
    excludeSemantics: true,
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? appPrimaryColor.withValues(alpha: 0.12) : null,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 14,
            color: selected ? appPrimaryColor : popupIconColor,
          ),
        ),
      ),
    ),
  );
}

class _FilterRow extends StatelessWidget {
  const _FilterRow({
    required this.icon,
    required this.text,
    required this.checked,
    required this.onTap,
    this.indent = 0,
  });

  final IconData icon;
  final String text;
  final bool checked;
  final VoidCallback onTap;
  final double indent;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    checked: checked,
    label: text,
    onTap: onTap,
    excludeSemantics: true,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16 + indent, 0, 20, 0),
        child: SizedBox(
          height: 48,
          child: Row(
            children: [
              Icon(icon, size: 20, color: popupIconColor),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  text,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15, color: popupTextColor),
                ),
              ),
              if (checked)
                const Icon(
                  Icons.check_circle,
                  size: 20,
                  color: appPrimaryColor,
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
