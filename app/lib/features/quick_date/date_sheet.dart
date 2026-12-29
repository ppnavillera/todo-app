/// 달력 시트(S9-1) — spec.md §5.6 「직접 고르기」, 원본 캡처 `29`·`30c`·`59b`.
///
/// 값을 인자로 받아 고른 값을 돌려주기만 한다. 저장·알림·서버는 부르는 쪽이 한다. 알림 줄은 없다(5B).
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../app/layout.dart';
import '../../app/screen_strings.dart' as str;
import '../../core/clock/clock.dart';
import '../../core/clock/time_zones.dart';
import '../../core/rules/policies/policies.dart';
import '../../core/rules/quick_date/quick_date.dart';
import '../../core/rules/quick_date/quick_date_popup.dart';
import '../../core/rules/recurrence/custom_draft.dart';
import '../../core/rules/recurrence/preset.dart';
import '../../core/rules/recurrence/repeat_end.dart';
import '../../core/rules/recurrence/repeat_preview.dart';
import '../../core/rules/reminder_time/reminder_time.dart';
import '../../core/rules/schedule/duration_fields.dart';
import '../../core/rules/schedule/schedule_draft.dart';
import '../../core/rules/time/wall_clock.dart';
import '../reminder/reminder_picker_dialog.dart';
import '../reminder/reminder_strings.dart' as rm;
import '../repeat/repeat_custom_screen.dart';
import '../repeat/repeat_end_dialog.dart';
import '../repeat/repeat_preset_dialog.dart';
import '../repeat/repeat_strings.dart' as rs;
import 'date_layout.dart';
import 'date_strings.dart' as ds;
import 'date_widgets.dart';
import 'duration_tab.dart';
import 'korean_time_picker.dart';
import 'line_icons.dart';
import 'month_calendar.dart';

/// 시트의 결과. 취소(✕·바깥 누르기·뒤로)면 null 이다.
sealed class DateSheetResult {
  const DateSheetResult();
}

/// ✓. 처음 값과 같을 수 있으므로 저장할지는 부르는 쪽이 비교한다.
class DateSheetSaved extends DateSheetResult {
  const DateSheetSaved(this.draft);

  final ScheduleDraft draft;
}

/// 「날짜 삭제」.
class DateSheetDeleted extends DateSheetResult {
  const DateSheetDeleted();
}

/// 「시간 지우기」로 지우기 직전의 길이(마감 − 시작). 시간 지정이 아니거나 마감이 없으면 null.
@visibleForTesting
Duration? timedLength(DateSpec date) {
  final start = date.start;
  final due = date.due;
  return date.isAllDay || start == null || due == null
      ? null
      : due.difference(start);
}

/// 시각을 다시 넣은 [timed] 의 마감을 [length] 로 맞춘다. [length] 가 null 이면 그대로.
@visibleForTesting
DateSpec withRememberedLength(DateSpec timed, Duration? length) {
  final start = timed.start;
  return length == null || start == null || timed.isAllDay
      ? timed
      : DateSpec(start: start, due: start.add(length));
}

/// [pro] 는 시트가 열린 채 바뀔 수 있다. [onOpenSettings] 는 설정 화면을 시트 위에 연다.
Future<DateSheetResult?> showDateSheet(
  BuildContext context, {
  required ScheduleDraft initial,
  required Clock clock,
  required TimeZones zones,
  required ValueListenable<bool> pro,
  required VoidCallback onOpenSettings,
  SmartTimeSettings smartTimes = const SmartTimeSettings(),
  WeekStartDay weekStart = defaultWeekStartDay,
  List<DateTime> exDates = const [],
  bool simpleList = false,
  bool fromQuickAdd = false,
  Widget? banner,
  ({int free, int pro}) reminderLimits = reminderLimitFallback,
  RecentReminders recentReminders = const RecentReminders(),
}) => showModalBottomSheet<DateSheetResult>(
  context: context,
  isScrollControlled: true,
  enableDrag: false,
  backgroundColor: Colors.transparent,
  barrierColor: detailScrimColor,
  constraints: const BoxConstraints(maxWidth: popupSheetMaxWidth),
  builder: (_) => DateSheet(
    initial: initial,
    clock: clock,
    zones: zones,
    pro: pro,
    onOpenSettings: onOpenSettings,
    smartTimes: smartTimes,
    weekStart: weekStart,
    exDates: exDates,
    simpleList: simpleList,
    fromQuickAdd: fromQuickAdd,
    banner: banner,
    reminderLimits: reminderLimits,
    recentReminders: recentReminders,
  ),
);

/// 최근 사용 알림: 시간 지정·종일을 따로 둔다 (§5.10.2).
class RecentReminders {
  const RecentReminders({this.timed = const [], this.allDay = const []});

  final List<String> timed;
  final List<String> allDay;
}

class DateSheet extends StatefulWidget {
  const DateSheet({
    super.key,
    required this.initial,
    required this.clock,
    required this.zones,
    required this.pro,
    required this.onOpenSettings,
    this.smartTimes = const SmartTimeSettings(),
    this.weekStart = defaultWeekStartDay,
    this.exDates = const [],
    this.simpleList = false,
    this.fromQuickAdd = false,
    this.banner,
    this.reminderLimits = reminderLimitFallback,
    this.recentReminders = const RecentReminders(),
  });

  final ScheduleDraft initial;
  final Clock clock;
  final TimeZones zones;
  final ValueListenable<bool> pro;
  final VoidCallback onOpenSettings;
  final SmartTimeSettings smartTimes;
  final WeekStartDay weekStart;

  /// 저장돼 있는 제외 날짜. 날짜·규칙·기준이 그대로일 때만 회차 표시에서 뺀다 (바꾸면 비워진다 §5.9.8).
  final List<DateTime> exDates;
  final bool simpleList;
  final bool fromQuickAdd;

  /// 시트 맨 위에 보일 것. 시트가 가리는 화면의 안내를 부르는 쪽이 넘긴다 (5A 계약 A20b).
  final Widget? banner;

  /// 할 일당 알림 수 (무료·Pro, `plan_limits`).
  final ({int free, int pro}) reminderLimits;
  final RecentReminders recentReminders;

  @override
  State<DateSheet> createState() => _DateSheetState();
}

class _DateSheetState extends State<DateSheet> {
  late ScheduleDraft _draft = widget.initial;
  late DateTime _month = _monthOf(widget.initial.date.start ?? _today);
  bool _durationShown = false;

  /// 「지속 시간」 탭에서 고치는 중인 값 (끝이 시작보다 이른 값도 들고 있다).
  DurationFields? _duration;

  /// 지금 마감이 끝 기준 알림을 고르면서 함께 넣은 것이다. 그 알림을 빼면 마감도 뺀다 (Q259).
  bool _dueForReminder = false;

  /// 「시간 지우기」로 지운 길이. 이 창이 열려 있는 동안만 기억한다 (사람 결정 2026-12-25).
  Duration? _clearedLength;

  DateTime get _wallNow => wallOf(widget.clock.now(), widget.zones.appZone);
  DateTime get _today => startOfDay(_wallNow);

  /// [day] 에 시각을 새로 넣을 때의 처음 값: 다음 정시. 그날이 오늘(또는 날짜 없음)인데 다음 정시가 자정을 넘으면 0시는
  /// 이미 지난 시각이라 23시대의 아직 안 지난 시각으로 둔다.
  int _defaultMinute(DateTime? day) {
    final now = _wallNow;
    if (now.hour < 23 || (day != null && startOfDay(day) != _today)) {
      return (now.hour + 1) % 24 * 60;
    }
    return 23 * 60 + (now.minute < 55 ? 55 : 59);
  }

  static DateTime _monthOf(DateTime day) => DateTime.utc(day.year, day.month);

  DurationFields get _fields =>
      _duration ??
      DurationFields.from(
        _draft.date,
        defaultDay: _today,
        defaultStartMinute: _defaultMinute(_draft.date.start),
      );

  void _apply(ScheduleDraft next) => setState(() {
    _draft = next;
    _duration = null;
    final start = next.date.start;
    if (start != null) {
      _month = _monthOf(start);
    }
  });

  /// [base] 에 시각을 넣는다. 지웠던 시각을 다시 넣는 것이면 길이를 되살린다.
  void _enterTime(ScheduleDraft base, int minute) {
    var next = base.withTime(
      minute,
      now: widget.clock.now(),
      zones: widget.zones,
    );
    if (base.date.isAllDay) {
      next = next.withDate(withRememberedLength(next.date, _clearedLength));
    }
    _clearedLength = null;
    _apply(next);
  }

  void _clearTime() {
    _clearedLength = timedLength(_draft.date);
    _apply(_draft.withoutTime(now: widget.clock.now(), zones: widget.zones));
  }

  void _durationChanged(DurationFields fields) => setState(() {
    // 「하루 종일」을 끄는 것도 시각을 다시 넣는 길이다: 지운 길이를 되살린다 (Q214). 탭에서 값을 새로 정하면 버린다.
    final length = _fields.allDay && !fields.allDay ? _clearedLength : null;
    _clearedLength = null;
    final next = length == null ? fields : fields.withLength(length);
    _duration = next;
    _dueForReminder = false;
    if (next.isValid) {
      _draft = _draft.withDate(next.toDateSpec());
    }
  });

  void _close([DateSheetResult? result]) => Navigator.of(context).pop(result);

  /// 지금 ✓ 를 누르면 저장될 일정. 「지속 시간」 탭에 보이는 시작~끝을 그대로 돌려준다: 마감이 없는 시간 지정은
  /// 탭에서 기본 길이로 보인다. 알림 줄도 이 값을 보여 준다(시각이 생기면 함께 붙는 알림이 숨지 않게, A47).
  ScheduleDraft get _resolved {
    final draft = _draft;
    if (_durationShown && draft.date.due == null) {
      final fields = _fields;
      // 끝이 시작보다 이른 값은 저장할 값이 아니다.
      if (!fields.allDay && fields.isValid) {
        return draft.withDate(fields.toDateSpec());
      }
    }
    return draft;
  }

  /// 알림만 [next] 로 바꾼다. 「지속 시간」 탭에 보이는 1시간은 마감으로 고른 것이 아니라서 남기지 않는다. 끝 기준 알림을
  /// 고른 때만 그 마감이 있어야 해서 함께 두고, 그 알림을 빼면 함께 뺀다 [추정] (Q259). 날짜 없는 할 일은 탭에 보이는
  /// 시작만 남긴다.
  void _applyReminders(List<String> next) {
    final pending = _duration;
    if (pending != null && !pending.isValid) {
      // 끝이 시작보다 이른 동안에는 알림만 바꾼다: 고치던 값·안내·✓ 막힘이 그대로 남는다.
      setState(() => _draft = _draft.withReminders(next));
      return;
    }
    final needsDue = next.any((t) => ReminderTrigger.parse(t).relatedEnd);
    final shown = _resolved;
    final ScheduleDraft base;
    if (needsDue) {
      _dueForReminder = _dueForReminder || _draft.date.due == null;
      base = shown;
    } else if (_dueForReminder && !_draft.date.isAllDay) {
      _dueForReminder = false;
      base = _draft.withDate(DateSpec(start: _draft.date.start));
    } else if (shown.date.due == _draft.date.due) {
      base = shown;
    } else {
      base = _draft.date.start != null
          ? _draft
          : _draft.withDate(DateSpec(start: shown.date.start));
    }
    _apply(base.dated(_today).withReminders(next));
  }

  void _save() {
    final draft = _resolved;
    _close(
      DateSheetSaved(saveWithoutDateUsesToday ? draft.dated(_today) : draft),
    );
  }

  Future<void> _pickTime() async {
    final start = _draft.date.start;
    final timed = start != null && !_draft.date.isAllDay;
    final minute = await pickTimeOfDay(
      context,
      initialMinute: timed
          ? start.hour * 60 + start.minute
          : _defaultMinute(start),
    );
    if (minute == null || !mounted) {
      return;
    }
    _enterTime(_draft, minute);
  }

  /// 「알림」 줄 (S11). 날짜 없는 할 일에서 알림을 고르면 오늘 종일이 된다.
  Future<void> _pickReminders() async {
    final base = _resolved;
    final date = base.date;
    final timed = date.start != null && !date.isAllDay;
    final picked = await showReminderPicker(
      context,
      isAllDay: !timed,
      start: date.start ?? _today,
      due: date.due,
      current: base.reminders,
      limit: widget.pro.value
          ? widget.reminderLimits.pro
          : widget.reminderLimits.free,
      proLimit: widget.reminderLimits.pro,
      now: _wallNow,
      recent: timed
          ? widget.recentReminders.timed
          : widget.recentReminders.allDay,
    );
    if (picked == null || !mounted || listEquals(picked, base.reminders)) {
      return;
    }
    _applyReminders(picked);
  }

  Future<void> _pickRepeat() async {
    final today = _today;
    final start = _draft.date.start ?? today;
    final rule = _draft.rule;
    final checked = rule == null
        ? Preset.none
        : rs.presetOf(rule, _draft.basis);
    final picked = await showRepeatPresetDialog(
      context,
      start: start,
      checked: checked,
      simpleList: widget.simpleList,
    );
    if (picked == null || !mounted) {
      return;
    }
    if (picked == Preset.custom) {
      await _pickCustom(start, today);
      return;
    }
    // 같은 것을 다시 고르면 종료 조건까지 그대로 둔다. 다른 것을 고를 때는 [presetChangeDropsRepeatEnd].
    if (picked == checked) {
      return;
    }
    var next = _draft.withRepeat(
      presetRule(picked, start: start),
      picked == Preset.none ? null : presetBasis,
      today: today,
    );
    if (!presetChangeDropsRepeatEnd) {
      next = next.withEnd(repeatEndOf(rule));
    }
    _apply(next);
  }

  Future<void> _pickCustom(DateTime start, DateTime today) async {
    final result = await showCustomRepeatScreen(
      context,
      initial: CustomDraft.from(
        rule: _draft.rule,
        basis: _draft.basis,
        start: start,
        today: today,
      ),
      today: today,
    );
    if (result == null || !mounted) {
      return;
    }
    final custom = result.rule;
    // 아무것도 안 바꿨으면 규칙을 다시 쓰지 않는다.
    final rule = _draft.rule;
    if (rule != null &&
        custom != null &&
        custom.rule == rule &&
        custom.basis == (_draft.basis ?? custom.basis) &&
        result.end == repeatEndOf(rule)) {
      return;
    }
    var next = _draft.withRepeat(custom?.rule, custom?.basis, today: today);
    if (custom != null) {
      next = next.withEnd(result.end);
    }
    _apply(next);
  }

  Future<void> _pickEnd() async {
    final rule = _draft.rule!;
    final end = await showRepeatEndDialog(
      context,
      rule: rule,
      taskDate: _draft.date.start ?? _today,
      currentYear: _today.year,
      current: repeatEndOf(rule),
    );
    if (end == null || !mounted) {
      return;
    }
    _apply(_draft.withEnd(end));
  }

  Widget _tab(String name, bool duration) => UnderlineTab(
    name: name,
    selected: _durationShown == duration,
    onTap: () => setState(() {
      _durationShown = duration;
      _duration = null;
    }),
  );

  Widget _header(bool pro) {
    // 잠긴 「지속 시간」 탭에는 ✓ 가 없다 (캡처 `34`).
    final locked = _durationShown && !pro;
    final valid = !_durationShown || (_duration?.isValid ?? true);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
      child: Row(
        children: [
          LineIconButton(
            LineGlyph.close,
            name: str.a11yClose,
            size: 24,
            onTap: _close,
          ),
          Expanded(
            child: Wrap(
              children: [_tab(ds.dateTab, false), _tab(ds.durationTab, true)],
            ),
          ),
          if (locked)
            const SizedBox(width: 48)
          else
            LineIconButton(
              LineGlyph.check,
              name: str.a11ySave,
              size: 24,
              onTap: valid ? _save : null,
            ),
        ],
      ),
    );
  }

  /// 빠른 추가에서 연 시트의 단추 (§5.7). 고르기만 하고 닫지 않는다.
  Widget _quickButtons() {
    DateTime day(QuickDateValue value) => quickDate(
      value,
      now: widget.clock.now(),
      zones: widget.zones,
      weekStart: widget.weekStart,
    );
    Widget button(
      String name,
      LineGlyph glyph,
      VoidCallback onTap, [
      String? text,
    ]) => Expanded(
      child: Semantics(
        label: name,
        button: true,
        onTap: onTap,
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(dateCardRadius),
          child: Column(
            children: [
              const SizedBox(height: 6),
              LineIcon(
                glyph,
                size: 34,
                color: appPrimaryColor,
                stroke: 1.7,
                text: text,
              ),
              const SizedBox(height: 6),
              Text(
                name,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: popupIconColor),
              ),
              const SizedBox(height: 6),
            ],
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          button(
            ds.quickToday,
            LineGlyph.calendarText,
            () => _apply(_draft.pickDay(day(QuickDateValue.today))),
            '${_today.day}',
          ),
          button(
            ds.quickTomorrow,
            LineGlyph.sunrise,
            () => _apply(_draft.pickDay(day(QuickDateValue.tomorrow))),
          ),
          button(
            ds.quickNextMonday,
            LineGlyph.calendarText,
            () => _apply(_draft.pickDay(day(QuickDateValue.nextMonday))),
            'MO', // 시트는 대문자 (캡처 55). 팝업은 「Mo」(캡처 31).
          ),
          button(
            ds.quickThisEvening,
            LineGlyph.moon,
            () => _enterTime(
              _draft.pickDay(day(QuickDateValue.today)),
              timeCellMinute('evening', widget.smartTimes),
            ),
          ),
        ],
      ),
    );
  }

  /// 「시간」·「반복」·「반복 종료」 줄. 값이 있으면 파랗고 오른쪽에 ✕ 가 있다.
  Widget _row({
    required LineGlyph glyph,
    required String title,
    required String? value,
    required VoidCallback onTap,
    required String clearName,
    required VoidCallback onClear,
  }) {
    final set = value != null;
    final color = set ? appPrimaryColor : popupTextColor;
    // 값이 있으면 ✕, 없으면 >. 둘 다 같은 너비라 글자의 오른쪽 끝이 맞는다 (캡처 `30c`).
    const trailingWidth = 38.0;
    return SizedBox(
      height: dateRowHeight,
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              label: '$title ${value ?? ds.noneValue}',
              button: true,
              onTap: onTap,
              excludeSemantics: true,
              child: InkWell(
                onTap: onTap,
                child: SizedBox(
                  height: dateRowHeight,
                  child: Row(
                    children: [
                      const SizedBox(width: datePadding),
                      // 값이 없는 줄의 그림은 글보다 옅고 가늘다 (캡처 29·55).
                      LineIcon(
                        glyph,
                        size: 22,
                        color: set ? appPrimaryColor : dateRowIconColor,
                        stroke: set ? 1.8 : 1.5,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: dateRowFontSize,
                          color: color,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          value ?? ds.noneValue,
                          textAlign: TextAlign.end,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: dateRowFontSize,
                            color: set ? appPrimaryColor : dateFaintColor,
                          ),
                        ),
                      ),
                      if (!set)
                        const SizedBox(
                          width: trailingWidth,
                          child: Center(
                            child: LineIcon(
                              LineGlyph.chevronRight,
                              size: 18,
                              color: dateFaintColor,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (set)
            LineIconButton(
              LineGlyph.close,
              name: clearName,
              onTap: onClear,
              color: appPrimaryColor,
              size: 20,
              width: trailingWidth,
            ),
        ],
      ),
    );
  }

  Widget _rows({required bool withTime}) {
    final resolved = _resolved;
    final date = _draft.date;
    final start = date.start;
    final rule = _draft.rule;
    final today = _today;
    final end = rule == null ? null : repeatEndOf(rule);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(dateCardRadius),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            if (withTime)
              _row(
                glyph: LineGlyph.clock,
                title: ds.timeRow,
                value: start == null || date.isAllDay
                    ? null
                    : ds.timeText(start),
                onTap: _pickTime,
                clearName: ds.clearTime,
                onClear: _clearTime,
              ),
            _row(
              glyph: LineGlyph.alarm,
              title: ds.reminderRow,
              value: resolved.reminders.isEmpty
                  ? null
                  : [
                      for (final trigger in resolved.reminders)
                        rm.reminderName(
                          ReminderTrigger.parse(trigger),
                          isAllDay:
                              resolved.date.start == null ||
                              resolved.date.isAllDay,
                        ),
                    ].join(', '),
              onTap: _pickReminders,
              clearName: ds.clearReminders,
              onClear: () => _applyReminders(const []),
            ),
            _row(
              glyph: LineGlyph.repeat,
              title: ds.repeatRow,
              value: rule == null
                  ? null
                  : rs.repeatText(
                      rule,
                      _draft.basis,
                      start: start ?? today,
                      today: today,
                    ),
              onTap: _pickRepeat,
              clearName: ds.clearRepeat,
              onClear: () =>
                  _apply(_draft.withRepeat(null, null, today: today)),
            ),
            if (rule != null)
              _row(
                glyph: LineGlyph.repeatEnd,
                title: ds.repeatEndRow,
                value: end == null ? null : rs.endText(end, today.year),
                onTap: _pickEnd,
                clearName: ds.clearRepeatEnd,
                onClear: () => _apply(_draft.withEnd(null)),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _dateBody() {
    final today = _today;
    final date = _draft.date;
    final start = date.start;
    final unchanged =
        start == widget.initial.date.start &&
        _draft.rule == widget.initial.rule &&
        _draft.basis == widget.initial.basis;
    final shaded = upcomingRepeatDays(
      rule: _draft.rule,
      basis: _draft.basis,
      start: start,
      today: today,
      from: _month,
      to: DateTime.utc(_month.year, _month.month + 1, 0),
      exDates: unchanged ? widget.exDates : const [],
    );
    const inset = EdgeInsets.symmetric(horizontal: datePadding - 8);
    return [
      if (widget.fromQuickAdd) _quickButtons(),
      MonthCalendar(
        month: _month,
        currentYear: today.year,
        today: today,
        selected: {startOfDay(start ?? today)},
        shaded: shaded,
        onDay: (day) => _apply(_draft.pickDay(day)),
        onMonth: (month) => setState(() => _month = month),
      ),
      const SizedBox(height: 8),
      Padding(padding: inset, child: _rows(withTime: true)),
      // 처음에 날짜가 있던 할 일에만 (§5.6).
      if (widget.initial.date.start != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Center(
            child: Semantics(
              label: ds.deleteDateName,
              button: true,
              onTap: () => _close(const DateSheetDeleted()),
              excludeSemantics: true,
              child: TextButton(
                onPressed: () => _close(const DateSheetDeleted()),
                child: const Text(
                  ds.deleteButton,
                  style: TextStyle(fontSize: 15, color: dateDeleteColor),
                ),
              ),
            ),
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return ValueListenableBuilder<bool>(
      valueListenable: widget.pro,
      builder: (context, pro, _) => ClipRRect(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(popupSheetTopRadius),
        ),
        child: Material(
          color: popupSheetBackground,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: media.size.height * dateSheetMaxHeightFraction,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ?widget.banner,
                _header(pro),
                Flexible(
                  child: SingleChildScrollView(
                    // 달력은 캡처처럼 바깥 여백이 좁고, 카드는 [datePadding] 만큼 들어간다.
                    padding: EdgeInsets.fromLTRB(
                      8,
                      4,
                      8,
                      datePadding + media.padding.bottom,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: _durationShown
                          ? [
                              for (final child in [
                                DurationTab(
                                  fields: _fields,
                                  today: _today,
                                  locked: !pro,
                                  onChanged: _durationChanged,
                                  onOpenSettings: widget.onOpenSettings,
                                ),
                                const SizedBox(height: 8),
                                // 잠긴 탭의 줄은 흐리게 보이기만 한다.
                                IgnorePointer(
                                  ignoring: !pro,
                                  child: Opacity(
                                    opacity: pro ? 1 : lockedOpacity,
                                    child: _rows(withTime: false),
                                  ),
                                ),
                              ])
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: datePadding - 8,
                                  ),
                                  child: child,
                                ),
                            ]
                          : _dateBody(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
