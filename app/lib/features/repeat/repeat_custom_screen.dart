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
import '../quick_date/date_widgets.dart';
import '../quick_date/line_icons.dart';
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
  /// 「반복 유형」 목록의 폭과 한 줄 높이 (캡처 `36b`).
  static const double _menuWidth = 240;
  static const double _menuItemHeight = 42;

  late CustomDraft _draft = widget.initial;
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
                  padding: const EdgeInsets.fromLTRB(
                    datePadding,
                    8,
                    datePadding,
                    datePadding,
                  ),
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

  Widget _header() => Padding(
    padding: const EdgeInsets.all(4),
    child: Row(
      children: [
        LineIconButton(
          LineGlyph.close,
          name: str.a11yClose,
          size: 24,
          onTap: () => Navigator.of(context).pop(),
        ),
        const SizedBox(width: 4),
        const Expanded(
          child: Text(
            rs.customTitle,
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
        ),
        LineIconButton(
          LineGlyph.check,
          name: str.a11ySave,
          size: 24,
          onTap: _done,
        ),
      ],
    ),
  );

  Widget _card(Widget child) => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(dateCardRadius),
    ),
    clipBehavior: Clip.antiAlias,
    child: Material(type: MaterialType.transparency, child: child),
  );

  /// 「반복 유형」 목록. 카드의 오른쪽에 붙여 연다 (캡처 `36b`).
  Future<void> _pickType(BuildContext anchor) async {
    final box = anchor.findRenderObject()! as RenderBox;
    final overlay =
        Navigator.of(anchor).overlay!.context.findRenderObject()! as RenderBox;
    final corner = box.localToGlobal(
      Offset(box.size.width, 0),
      ancestor: overlay,
    );
    final right = corner.dx - 10;
    final picked = await showMenu<CustomBasisTab>(
      context: anchor,
      position: RelativeRect.fromLTRB(
        right - _menuWidth,
        corner.dy + 10,
        overlay.size.width - right,
        0,
      ),
      constraints: const BoxConstraints.tightFor(width: _menuWidth),
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 2,
      menuPadding: const EdgeInsets.symmetric(vertical: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(dateCardRadius),
      ),
      items: [
        for (final entry in rs.repeatTypeNames.entries)
          PopupMenuItem(
            value: entry.key,
            height: _menuItemHeight,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Semantics(
              checked: entry.key == _draft.tab,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      entry.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w400,
                        color: entry.key == _draft.tab
                            ? appPrimaryColor
                            : popupTextColor,
                      ),
                    ),
                  ),
                  if (entry.key == _draft.tab)
                    const LineIcon(
                      LineGlyph.check,
                      size: 20,
                      color: appPrimaryColor,
                    ),
                ],
              ),
            ),
          ),
      ],
    );
    if (picked != null && mounted) {
      _set(_draft.withTab(picked));
    }
  }

  Widget _typeCard() {
    final current = rs.repeatTypeNames[_draft.tab]!;
    return Builder(
      builder: (anchor) => _card(
        // 화면 읽기에는 줄 하나가 단추다.
        Semantics(
          label: '${rs.repeatTypeLabel} $current',
          button: true,
          onTap: () => _pickType(anchor),
          excludeSemantics: true,
          child: InkWell(
            onTap: () => _pickType(anchor),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: datePadding,
                vertical: 13,
              ),
              child: Row(
                children: [
                  const Text(
                    rs.repeatTypeLabel,
                    style: TextStyle(fontSize: dateRowFontSize),
                  ),
                  const SizedBox(width: datePadding),
                  Expanded(
                    child: Text(
                      current,
                      textAlign: TextAlign.end,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: dateRowFontSize),
                    ),
                  ),
                  const SizedBox(width: 6),
                  const LineIcon(
                    LineGlyph.chevronDown,
                    size: 18,
                    color: dateFaintColor,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _datesBody() => [
    _card(
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
        child: MonthCalendar(
          month: _month,
          titleInset: 8,
          titleColor: popupIconColor,
          boldDays: true,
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
    padding: const EdgeInsets.fromLTRB(8, 14, 8, 14),
    child: Text(
      rs.describeDraft(_draft),
      style: const TextStyle(fontSize: 14, color: popupIconColor),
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
          padding: const EdgeInsets.fromLTRB(datePadding, 12, datePadding, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 완료일 기준에는 제목이 없다 (캡처 `38`).
              if (_draft.tab == CustomBasisTab.due)
                const Text(
                  rs.frequencyLabel,
                  style: TextStyle(fontSize: dateRowFontSize),
                ),
              // 바퀴 열의 너비 비는 원본에서 잰 것이다: 마감일 기준은 「매」·간격·단위의 가운데가 97·194·301(캡처 36),
              // 완료일 기준은 「매」가 없고 간격·단위가 140·270(캡처 38).
              Row(
                children: [
                  if (_draft.tab != CustomBasisTab.due) const Spacer(flex: 43),
                  if (_draft.tab == CustomBasisTab.due)
                    const Expanded(
                      flex: 130,
                      child: Center(
                        child: Text(
                          rs.everyLabel,
                          style: TextStyle(
                            fontSize: 20,
                            color: wheelCenterColor,
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    flex: _draft.tab == CustomBasisTab.due ? 64 : 130,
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
                    flex: _draft.tab == CustomBasisTab.due ? 151 : 130,
                    child: Wheel(
                      // 탭에 따라 항목 수가 달라 새로 만든다.
                      key: ValueKey(units.length),
                      name: rs.unitWheelName,
                      items: [for (final u in units) rs.unitNames[u]!],
                      index: units.indexOf(_draft.unit),
                      onChanged: (i) => _set(_draft.copyWith(unit: units[i])),
                    ),
                  ),
                  if (_draft.tab != CustomBasisTab.due) const Spacer(flex: 44),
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
        if (_draft.tab == CustomBasisTab.due && _draft.unit != CustomUnit.day)
          const SizedBox(height: datePadding),
        _card(
          SwitchRow(
            title: rs.skipWeekendLabel,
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
        height: 36.5,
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

  /// 일자 한 칸. 고른 날만 동그라미다 (캡처 `37`).
  Widget _dayCell({
    required int day,
    required bool selected,
    required VoidCallback onTap,
  }) => Semantics(
    label: '$day일',
    button: true,
    selected: selected,
    onTap: onTap,
    excludeSemantics: true,
    child: InkResponse(
      onTap: onTap,
      child: SizedBox(
        height: 39,
        child: Center(
          child: Container(
            width: 31,
            height: 31,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected ? appPrimaryColor : null,
            ),
            child: Text(
              '$day',
              style: TextStyle(
                fontSize: 15,
                color: selected ? Colors.white : popupTextColor,
              ),
            ),
          ),
        ),
      ),
    ),
  );

  /// [columns] 칸 격자 (마지막 줄은 왼쪽부터).
  Widget _grid(List<Widget> children, int columns, {double gap = 0}) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var row = 0; row < children.length; row += columns)
        Row(
          children: [
            for (var i = row; i < row + columns; i++)
              Expanded(
                child: i < children.length
                    ? Padding(padding: EdgeInsets.all(gap), child: children[i])
                    : const SizedBox.shrink(),
              ),
          ],
        ),
    ],
  );

  Widget _weekCard() => _card(
    Padding(
      padding: const EdgeInsets.fromLTRB(11, 12, 11, 17),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(left: 5),
            child: Text(
              rs.weekCardTitle,
              style: TextStyle(fontSize: dateRowFontSize),
            ),
          ),
          const SizedBox(height: 7),
          _grid(
            [
              for (final (code, name) in rs.weekdayChoices)
                _chip(
                  label: rs.weekdayName(code),
                  name: name,
                  selected: _draft.weekdays.contains(code),
                  onTap: () => _set(_draft.toggleWeekday(code)),
                ),
            ],
            4,
            gap: 5,
          ),
        ],
      ),
    ),
  );

  Widget _modeTabs<T>(
    Map<T, String> names,
    T current,
    ValueChanged<T> onSelected,
  ) => Padding(
    padding: const EdgeInsets.only(left: 4, top: 8),
    child: Wrap(
      children: [
        for (final entry in names.entries)
          UnderlineTab(
            name: entry.value,
            selected: entry.key == current,
            onTap: () => onSelected(entry.key),
            fontSize: 16,
            weight: FontWeight.w400,
          ),
      ],
    ),
  );

  /// 「On the ...」의 순서·요일 휠.
  Widget _nthWheels() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 28),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: SizedBox(
            width: 129,
            child: Wheel(
              name: rs.weekOrderWheelName,
              items: [for (final (_, name) in rs.nthChoices) name],
              index: rs.nthChoices.indexWhere((c) => c.$1 == _draft.nthWeek),
              onChanged: (i) =>
                  _set(_draft.copyWith(nthWeek: rs.nthChoices[i].$1)),
            ),
          ),
        ),
        Flexible(
          child: SizedBox(
            width: 129,
            child: Wheel(
              name: rs.weekdayWheelName,
              items: [for (final (_, name) in rs.weekdayChoices) name],
              index: rs.weekdayChoices.indexWhere(
                (c) => c.$1 == _draft.nthWeekday,
              ),
              onChanged: (i) =>
                  _set(_draft.copyWith(nthWeekday: rs.weekdayChoices[i].$1)),
            ),
          ),
        ),
      ],
    ),
  );

  /// 「마지막 날」은 글만 왼쪽에 있다 (캡처 `37`). 고르면 파랗게 보인다.
  Widget _lastDayRow() {
    final selected = _draft.monthDays.contains(lastMonthDay);
    void toggle() => _set(_draft.toggleMonthDay(lastMonthDay));
    return Semantics(
      label: rs.lastDay,
      button: true,
      selected: selected,
      onTap: toggle,
      excludeSemantics: true,
      child: InkWell(
        onTap: toggle,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          child: Text(
            rs.lastDay,
            style: TextStyle(
              fontSize: dateRowFontSize,
              color: selected ? appPrimaryColor : popupTextColor,
              fontWeight: selected ? FontWeight.w700 : null,
            ),
          ),
        ),
      ),
    );
  }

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
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _grid([
                  for (var day = 1; day <= 31; day++)
                    _dayCell(
                      day: day,
                      selected: _draft.monthDays.contains(day),
                      onTap: () => _set(_draft.toggleMonthDay(day)),
                    ),
                ], 7),
                _lastDayRow(),
              ],
            ),
          ),
          MonthlyMode.nth => _nthWheels(),
          MonthlyMode.workday => Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Wheel(
              name: rs.monthlyModeNames[MonthlyMode.workday]!,
              items: [for (final (_, name) in rs.workdayChoices) name],
              index: _draft.workdayFlag < 0 ? 1 : 0,
              onChanged: (i) =>
                  _set(_draft.copyWith(workdayFlag: rs.workdayChoices[i].$1)),
            ),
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
            onChanged: (i) => _set(_draft.copyWith(month: i + 1)),
          ),
          if (_draft.yearlyMode == YearlyMode.nth)
            _nthWheels()
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
              child: _grid([
                for (var day = 1; day <= days; day++)
                  _dayCell(
                    day: day,
                    selected: _draft.effectiveYearDay == day,
                    onTap: () => _set(_draft.copyWith(yearDay: day)),
                  ),
              ], 7),
            ),
        ],
      ),
    );
  }
}
