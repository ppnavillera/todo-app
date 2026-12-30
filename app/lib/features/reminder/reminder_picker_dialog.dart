/// 알림 선택(S11) — spec.md §5.10.2, F7, 원본 캡처 `41`·`42`·`52`. 고른 값만 돌려주고 저장하지 않는다.
library;

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../app/screen_strings.dart' as str;
import '../../core/rules/policies/policies.dart';
import '../../core/rules/reminder_time/reminder_time.dart';
import '../../platform/notifications/notifications.dart';
import '../quick_date/date_layout.dart';
import '../quick_date/date_widgets.dart';
import '../quick_date/line_icons.dart';
import 'reminder_custom_dialog.dart';
import 'reminder_strings.dart' as rm;

/// 「확인」의 결과는 알림(TRIGGER 문자열) 목록이고 「없음」이면 빈 목록이다. 「취소」·바깥 누르기면 null.
/// 손대지 않으면 [current] 를 그대로 돌려주므로 저장할지는 부르는 쪽이 비교한다.
///
/// - [start]·[due]·[now] 는 할 일 시간대의 벽시계 값. 날짜 없는 할 일이면 [start] 에 오늘을 넘긴다.
/// - [recent] 는 종일·시간 지정 가운데 이 할 일에 맞는 최근 사용 목록.
/// - [limit] 는 지금 사용자의 할 일당 알림 수, [proLimit] 는 Pro 의 수다 (`plan_limits`).
Future<List<String>?> showReminderPicker(
  BuildContext context, {
  required bool isAllDay,
  required DateTime start,
  required DateTime? due,
  required List<String> current,
  required int limit,
  required int proLimit,
  required DateTime now,
  List<String> recent = const [],
  bool openTabNotice = remindersNeedOpenTab,
}) => showDialog<List<String>>(
  context: context,
  barrierColor: popupScrimColor,
  builder: (_) => ReminderPickerDialog(
    isAllDay: isAllDay,
    start: start,
    due: due,
    current: current,
    limit: limit,
    proLimit: proLimit,
    now: now,
    recent: recent,
    openTabNotice: openTabNotice,
  ),
);

class ReminderPickerDialog extends StatefulWidget {
  const ReminderPickerDialog({
    super.key,
    required this.isAllDay,
    required this.start,
    required this.due,
    required this.current,
    required this.limit,
    required this.proLimit,
    required this.now,
    this.recent = const [],
    this.openTabNotice = false,
  });

  final bool isAllDay;
  final DateTime start;
  final DateTime? due;
  final List<String> current;
  final int limit;
  final int proLimit;
  final DateTime now;
  final List<String> recent;

  /// 탭이 열려 있을 때만 알림이 오는 곳(웹)이면 그 안내를 적는다.
  final bool openTabNotice;

  @override
  State<ReminderPickerDialog> createState() => _ReminderPickerDialogState();
}

class _ReminderPickerDialogState extends State<ReminderPickerDialog> {
  late ReminderSelection _selection = ReminderSelection(widget.current);

  List<ReminderOption> get _options => buildReminderOptions(
    isAllDay: widget.isAllDay,
    start: widget.start,
    due: widget.due,
    existing: _selection.known,
    recent: widget.recent,
  );

  Future<void> _showLimit() => showDialog<void>(
    context: context,
    barrierColor: popupScrimColor,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: dialogSideMargin,
        vertical: 24,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(dialogRadius),
      ),
      content: Text(
        rm.limitMessage(limit: widget.limit, proLimit: widget.proLimit),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text(str.confirmButton),
        ),
      ],
    ),
  );

  /// null 이면 한도에 걸린 것.
  void _apply(ReminderSelection? next) {
    if (next == null) {
      _showLimit();
    } else {
      setState(() => _selection = next);
    }
  }

  Future<void> _custom() async {
    final trigger = await showReminderCustomDialog(
      context,
      isAllDay: widget.isAllDay,
      start: widget.start,
      due: widget.due,
      now: widget.now,
    );
    if (trigger != null && mounted) {
      _apply(_selection.withCustom(trigger, limit: widget.limit));
    }
  }

  void _confirm() {
    final result = _selection.confirmed(_options, limit: widget.limit);
    if (result == null) {
      _showLimit();
    } else {
      Navigator.of(context).pop(result);
    }
  }

  Widget _checkRow(
    String name,
    String? detail, {
    required bool checked,
    required VoidCallback onTap,
  }) => Semantics(
    label: detail == null ? name : '$name $detail',
    button: true,
    checked: checked,
    onTap: onTap,
    excludeSemantics: true,
    child: InkWell(
      onTap: onTap,
      child: _rowBody(
        Text.rich(
          TextSpan(
            text: name,
            style: TextStyle(
              fontSize: 16,
              color: checked ? appPrimaryColor : popupTextColor,
            ),
            children: [
              if (detail != null)
                TextSpan(
                  text: ' $detail',
                  style: const TextStyle(fontSize: 14, color: dateFaintColor),
                ),
            ],
          ),
        ),
        checked
            ? const LineIcon(
                LineGlyph.check,
                color: appPrimaryColor,
                size: 22,
                stroke: 1.5,
              )
            : null,
      ),
    ),
  );

  Widget _rowBody(Widget text, Widget? trailing) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 48),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
      child: Row(
        children: [
          Expanded(child: text),
          ?trailing,
        ],
      ),
    ),
  );

  Widget _customRow() => Semantics(
    label: rm.customRow,
    button: true,
    onTap: _custom,
    excludeSemantics: true,
    child: InkWell(
      onTap: _custom,
      child: _rowBody(
        const Text(
          rm.customRow,
          style: TextStyle(fontSize: 16, color: popupTextColor),
        ),
        const LineIcon(
          LineGlyph.chevronRight,
          color: dateFaintColor,
          size: 20,
          stroke: 1.5,
        ),
      ),
    ),
  );

  Widget _optionRow(ReminderOption option) {
    final trigger = option.trigger!;
    final (name, detail) = rm.reminderParts(trigger, isAllDay: widget.isAllDay);
    return _checkRow(
      name,
      detail,
      checked: _selection.isChecked(trigger),
      onTap: () => _apply(_selection.toggled(trigger, limit: widget.limit)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final options = _options;
    final recentAt = options.indexWhere(
      (o) => o.kind == ReminderOptionKind.head && o.label == 'recent',
    );
    final main = [
      for (final o in recentAt < 0 ? options : options.take(recentAt))
        if (o.kind != ReminderOptionKind.head) _optionRow(o),
    ];
    final recent = [
      if (recentAt >= 0) ...[
        const Padding(
          padding: EdgeInsets.fromLTRB(24, 10, 24, 2),
          child: Text(
            reminderRecentHeading,
            style: TextStyle(fontSize: 13, color: dateFaintColor),
          ),
        ),
        for (final o in options.skip(recentAt + 1)) _optionRow(o),
      ],
    ];
    return DateDialog(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 22, 24, 8),
            child: Text(
              rm.pickerTitle,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _checkRow(
                    rm.noneRow,
                    null,
                    checked: _selection.selected.isEmpty,
                    onTap: () => _apply(_selection.cleared()),
                  ),
                  ...main,
                  if (reminderRecentAboveCustomRow) ...recent,
                  _customRow(),
                  if (!reminderRecentAboveCustomRow) ...recent,
                ],
              ),
            ),
          ),
          if (widget.openTabNotice)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: Semantics(
                container: true,
                label: rm.webOpenTabNotice,
                child: const ExcludeSemantics(
                  child: Text(
                    rm.webOpenTabNotice,
                    style: TextStyle(fontSize: 13, color: dateFaintColor),
                  ),
                ),
              ),
            ),
          DialogActions(
            actions: [
              (str.dialogCancel, () => Navigator.of(context).pop()),
              (str.confirmButton, _confirm),
            ],
          ),
        ],
      ),
    );
  }
}
