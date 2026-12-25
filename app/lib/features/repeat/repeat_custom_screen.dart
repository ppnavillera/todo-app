/// 사용자 지정 반복 화면(S10-1) — spec.md §5.9.2, 원본 캡처 `36`~`39`. 고른 규칙만 돌려주고 저장하지 않는다.
library;

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../app/layout.dart';
import '../../app/screen_strings.dart' as str;
import '../../core/rules/recurrence/custom_draft.dart';
import '../../core/rules/recurrence/custom_rule.dart';
import '../../core/rules/recurrence/repeat_end.dart';
import '../../core/rules/time/wall_clock.dart';
import '../quick_date/date_layout.dart';
import '../quick_date/month_calendar.dart';
import 'repeat_strings.dart' as rs;
import 'wheel.dart';

/// ✓ 로 닫은 결과. [rule] 이 null 이면 「특정 날짜」를 모두 지운 것(반복 없음, §5.9.2).
class CustomRepeatResult {
  const CustomRepeatResult(this.rule, {this.end});

  final CustomRuleResult? rule;

  /// 화면을 열 때 있던 종료 조건 (완료일 기준 규칙에는 들어가지 않으므로 부르는 쪽이 다시 붙인다).
  final RepeatEnd? end;
}

/// ✕·뒤로가기면 null (아무것도 바꾸지 않는다).
Future<CustomRepeatResult?> showCustomRepeatScreen(
  BuildContext context, {
  required CustomDraft initial,
  required DateTime today,
}) => Navigator.of(context).push<CustomRepeatResult>(
  MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => CustomRepeatScreen(initial: initial, today: today),
  ),
);

class CustomRepeatScreen extends StatefulWidget {
  const CustomRepeatScreen({
    super.key,
    required this.initial,
    required this.today,
  });

  final CustomDraft initial;

  /// 앱 시간대의 오늘.
  final DateTime today;

  @override
  State<CustomRepeatScreen> createState() => _CustomRepeatScreenState();
}

class _CustomRepeatScreenState extends State<CustomRepeatScreen> {
  late CustomDraft _draft = widget.initial;
  final _typeMenu = GlobalKey<PopupMenuButtonState<CustomBasisTab>>();
  late DateTime _month = () {
    final dates = widget.initial.dates.toList()..sort();
    final day = dates.isEmpty ? widget.today : dates.first;
    return DateTime.utc(day.year, day.month);
  }();

  void _set(CustomDraft next) => setState(() => _draft = next);

  void _done() => Navigator.of(
    context,
  ).pop(CustomRepeatResult(_draft.toResult(), end: _draft.end));

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: popupSheetBackground,
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: popupSheetMaxWidth),
          child: Column(
            children: [
              _header(),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(datePadding),
                  children: [
                    _typeCard(),
                    const SizedBox(height: datePadding),
                    if (_draft.tab == CustomBasisTab.dates)
                      ..._datesBody()
                    else
                      ..._ruleBody(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _header() {
    Widget button(IconData icon, String name, VoidCallback onTap) => Semantics(
      label: name,
      button: true,
      onTap: onTap,
      excludeSemantics: true,
      child: IconButton(onPressed: onTap, icon: Icon(icon)),
    );
    return Padding(
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          button(Icons.close, str.a11yClose, () => Navigator.of(context).pop()),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              rs.customTitle,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
          ),
          button(Icons.check, str.a11ySave, _done),
        ],
      ),
    );
  }

  Widget _card(Widget child) => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(dateCardRadius),
    ),
    clipBehavior: Clip.antiAlias,
    child: Material(type: MaterialType.transparency, child: child),
  );

  Widget _typeCard() {
    final current = rs.repeatTypeNames[_draft.tab]!;
    return _card(
      // 화면 읽기에는 줄 하나가 단추다 (단추 안쪽에 이름을 달면 메뉴 단추의 것과 합쳐진다).
      Semantics(
        label: '${rs.repeatTypeLabel} $current',
        button: true,
        onTap: () => _typeMenu.currentState?.showButtonMenu(),
        excludeSemantics: true,
        child: PopupMenuButton<CustomBasisTab>(
          key: _typeMenu,
          tooltip: '',
          onSelected: (tab) => _set(_draft.withTab(tab)),
          itemBuilder: (_) => [
            for (final entry in rs.repeatTypeNames.entries)
              CheckedPopupMenuItem(
                value: entry.key,
                checked: entry.key == _draft.tab,
                child: Text(entry.value),
              ),
          ],
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: datePadding,
              vertical: 14,
            ),
            child: Row(
              children: [
                const Text(rs.repeatTypeLabel),
                const SizedBox(width: datePadding),
                Expanded(child: Text(current, textAlign: TextAlign.end)),
                const Icon(Icons.expand_more, color: dateFaintColor),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _datesBody() => [
    _card(
      Padding(
        padding: const EdgeInsets.all(8),
        child: MonthCalendar(
          month: _month,
          currentYear: widget.today.year,
          selected: _draft.dates,
          // 지난 날은 새로 고를 수 없다. 이미 고른 지난 날은 끌 수 있다.
          isDisabled: (day) =>
              day.isBefore(startOfDay(widget.today)) &&
              !_draft.dates.contains(day),
          onDay: (day) => _set(_draft.toggleDate(day, today: widget.today)),
          onMonth: (month) => setState(() => _month = month),
        ),
      ),
    ),
    _description(),
  ];

  Widget _description() => Padding(
    padding: const EdgeInsets.all(8),
    child: Text(
      rs.describeDraft(_draft),
      style: const TextStyle(color: popupIconColor),
    ),
  );

  List<Widget> _ruleBody() {
    final units = _draft.units;
    final intervals = [
      for (var n = _draft.intervalMin; n <= _draft.intervalMax; n++) '$n',
    ];
    return [
      _card(
        Padding(
          padding: const EdgeInsets.all(datePadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(rs.frequencyLabel),
              Row(
                children: [
                  if (_draft.tab == CustomBasisTab.due)
                    const Expanded(child: Center(child: Text(rs.everyLabel))),
                  Expanded(
                    child: Wheel(
                      name: rs.intervalWheelName,
                      items: intervals,
                      index: (_draft.interval - _draft.intervalMin).clamp(
                        0,
                        intervals.length - 1,
                      ),
                      onChanged: (i) => _set(
                        _draft.copyWith(interval: _draft.intervalMin + i),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Wheel(
                      // 탭에 따라 항목 수가 달라 새로 만든다.
                      key: ValueKey(units.length),
                      name: rs.unitWheelName,
                      items: [for (final u in units) rs.unitNames[u]!],
                      index: units.indexOf(_draft.unit),
                      onChanged: (i) => _set(_draft.copyWith(unit: units[i])),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      _description(),
      if (_draft.tab == CustomBasisTab.due)
        ...switch (_draft.unit) {
          CustomUnit.week => [_weekCard()],
          CustomUnit.month => [_monthCard()],
          CustomUnit.year => [_yearCard()],
          CustomUnit.day => const <Widget>[],
        },
      if (_draft.showsSkipWeekend) ...[
        const SizedBox(height: datePadding),
        _card(
          SwitchListTile(
            title: const Text(rs.skipWeekendLabel),
            value: _draft.skipWeekend,
            onChanged: (value) => _set(_draft.copyWith(skipWeekend: value)),
          ),
        ),
      ],
    ];
  }

  Widget _chip({
    required String label,
    required String name,
    required bool selected,
    required VoidCallback onTap,
  }) => Semantics(
    label: name,
    button: true,
    selected: selected,
    onTap: onTap,
    excludeSemantics: true,
    child: InkWell(
      onTap: onTap,
      customBorder: const StadiumBorder(),
      child: Container(
        height: 36,
        alignment: Alignment.center,
        decoration: ShapeDecoration(
          shape: const StadiumBorder(),
          color: selected ? appPrimaryColor : popupDialogFieldBackground,
        ),
        child: Text(
          label,
          style: TextStyle(color: selected ? Colors.white : popupIconColor),
        ),
      ),
    ),
  );

  /// [columns] 칸 격자 (마지막 줄은 왼쪽부터).
  Widget _grid(List<Widget> children, int columns) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var row = 0; row < children.length; row += columns)
        Row(
          children: [
            for (var i = row; i < row + columns; i++)
              Expanded(
                child: i < children.length
                    ? Padding(
                        padding: const EdgeInsets.all(3),
                        child: children[i],
                      )
                    : const SizedBox.shrink(),
              ),
          ],
        ),
    ],
  );

  Widget _weekCard() => _card(
    Padding(
      padding: const EdgeInsets.all(datePadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(rs.weekCardTitle),
          const SizedBox(height: 8),
          _grid([
            for (final (code, name) in rs.weekdayChoices)
              _chip(
                label: rs.weekdayName(code),
                name: name,
                selected: _draft.weekdays.contains(code),
                onTap: () => _set(_draft.toggleWeekday(code)),
              ),
          ], 4),
        ],
      ),
    ),
  );

  Widget _modeTabs<T>(
    Map<T, String> names,
    T current,
    ValueChanged<T> onSelected,
  ) => Wrap(
    children: [
      for (final entry in names.entries)
        Semantics(
          label: entry.value,
          button: true,
          selected: entry.key == current,
          onTap: () => onSelected(entry.key),
          excludeSemantics: true,
          child: InkWell(
            onTap: () => onSelected(entry.key),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Text(
                entry.value,
                style: TextStyle(
                  fontSize: 16,
                  color: entry.key == current
                      ? appPrimaryColor
                      : dateFaintColor,
                ),
              ),
            ),
          ),
        ),
    ],
  );

  /// 「On the ...」의 순서·요일 휠.
  Widget _nthWheels() => Row(
    children: [
      Expanded(
        child: Wheel(
          name: rs.weekOrderWheelName,
          items: [for (final (_, name) in rs.nthChoices) name],
          index: rs.nthChoices.indexWhere((c) => c.$1 == _draft.nthWeek),
          onChanged: (i) => _set(_draft.copyWith(nthWeek: rs.nthChoices[i].$1)),
        ),
      ),
      Expanded(
        child: Wheel(
          name: rs.weekdayWheelName,
          items: [for (final (_, name) in rs.weekdayChoices) name],
          index: rs.weekdayChoices.indexWhere((c) => c.$1 == _draft.nthWeekday),
          onChanged: (i) =>
              _set(_draft.copyWith(nthWeekday: rs.weekdayChoices[i].$1)),
        ),
      ),
    ],
  );

  Widget _monthCard() => _card(
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _modeTabs(
          rs.monthlyModeNames,
          _draft.monthlyMode,
          (mode) => _set(_draft.copyWith(monthlyMode: mode)),
        ),
        switch (_draft.monthlyMode) {
          MonthlyMode.each => Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _grid([
                  for (var day = 1; day <= 31; day++)
                    _chip(
                      label: '$day',
                      name: '$day일',
                      selected: _draft.monthDays.contains(day),
                      onTap: () => _set(_draft.toggleMonthDay(day)),
                    ),
                ], 7),
                Padding(
                  padding: const EdgeInsets.all(3),
                  child: SizedBox(
                    width: 112,
                    child: _chip(
                      label: rs.lastDay,
                      name: rs.lastDay,
                      selected: _draft.monthDays.contains(lastWeek),
                      onTap: () => _set(_draft.toggleMonthDay(lastWeek)),
                    ),
                  ),
                ),
              ],
            ),
          ),
          MonthlyMode.nth => _nthWheels(),
          MonthlyMode.workday => Wheel(
            name: rs.monthlyModeNames[MonthlyMode.workday]!,
            items: [for (final (_, name) in rs.workdayChoices) name],
            index: _draft.workdayFlag < 0 ? 1 : 0,
            onChanged: (i) =>
                _set(_draft.copyWith(workdayFlag: rs.workdayChoices[i].$1)),
          ),
        },
      ],
    ),
  );

  /// 매년: 월 휠 + 일자 또는 n번째 요일 [추정] (원본에서 못 봄).
  Widget _yearCard() {
    final days = DateTime.utc(2024, _draft.month + 1, 0).day;
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _modeTabs(
            rs.yearlyModeNames,
            _draft.yearlyMode,
            (mode) => _set(_draft.copyWith(yearlyMode: mode)),
          ),
          Wheel(
            name: rs.monthWheelName,
            items: [for (var m = 1; m <= 12; m++) rs.monthName(m)],
            index: _draft.month - 1,
            onChanged: (i) {
              final most = DateTime.utc(2024, i + 2, 0).day;
              _set(
                _draft.copyWith(
                  month: i + 1,
                  yearDay: _draft.yearDay > most ? most : _draft.yearDay,
                ),
              );
            },
          ),
          if (_draft.yearlyMode == YearlyMode.nth)
            _nthWheels()
          else
            Padding(
              padding: const EdgeInsets.all(8),
              child: _grid([
                for (var day = 1; day <= days; day++)
                  _chip(
                    label: '$day',
                    name: '$day일',
                    selected: _draft.yearDay == day,
                    onTap: () => _set(_draft.copyWith(yearDay: day)),
                  ),
              ], 7),
            ),
        ],
      ),
    );
  }
}
