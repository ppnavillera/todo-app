/// 반복 규칙이 읽고 쓰는 할 일의 값 모양 (00 §2.3 `tasks` 열의 뜻). 서버·DB 형식을 가져오지 않는다.
///
/// 날짜·시각은 벽시계 값(UTC 플래그 `DateTime`)이다 (`time/wall_clock.dart`).
library;

import 'repeat_rule.dart';

/// 체크리스트 항목.
class ChecklistItem {
  const ChecklistItem({required this.id, this.date, this.checked = false});

  final String id;
  final DateTime? date;
  final bool checked;

  ChecklistItem copyWith({Object? date = _keep, bool? checked}) =>
      ChecklistItem(
        id: id,
        date: identical(date, _keep) ? this.date : date as DateTime?,
        checked: checked ?? this.checked,
      );
}

class RepeatTask {
  const RepeatTask({
    required this.id,
    this.parentId,
    this.start,
    this.due,
    this.isAllDay = false,
    this.rule,
    this.basis,
    this.exDates = const [],
    this.reminders = const [],
    this.status = 0,
    this.completedAt,
    this.progress = 0,
    this.repeatFirstDate,
    this.repeatId,
    this.repeatReminderAt,
    this.remindAt,
    this.snoozedAt,
    this.focusMs = 0,
    this.isChecklist = false,
    this.items = const [],
    this.isCompletedCopy = false,
  });

  final String id;
  final String? parentId;
  final DateTime? start;
  final DateTime? due;
  final bool isAllDay;

  /// 반복 규칙 문자열 (`RRULE:`·`ERULE:` 접두어가 있거나 없음).
  final String? rule;

  /// 저장된 반복 기준 값 (`"0"`·`"1"`·`"2"`, 없을 수 있음).
  final String? basis;

  /// 제외 날짜 (그 회차 시작).
  final List<DateTime> exDates;

  /// 알림 `TRIGGER:…` 문자열 목록.
  final List<String> reminders;

  /// 상태: 0 미완료, 2 완료, −1 포기.
  final int status;
  final DateTime? completedAt;
  final int progress;
  final DateTime? repeatFirstDate;
  final String? repeatId;
  final DateTime? repeatReminderAt;

  /// 다시 알림 시각 / 미뤄 둔 알림.
  final DateTime? remindAt;
  final DateTime? snoozedAt;

  /// 할 일에 쌓인 집중 수치 (ms).
  final int focusMs;
  final bool isChecklist;
  final List<ChecklistItem> items;

  /// 예전 회차에서 남은 완료 사본인가 (하위 할 일 처리 3번). 식별 방법은 Q56 임시 처리 — 규칙은 값으로 받는다.
  final bool isCompletedCopy;

  RepeatRule? get parsedRule => RepeatRule.tryParse(rule);

  RepeatTask copyWith({
    String? id,
    Object? parentId = _keep,
    Object? start = _keep,
    Object? due = _keep,
    bool? isAllDay,
    Object? rule = _keep,
    Object? basis = _keep,
    List<DateTime>? exDates,
    List<String>? reminders,
    int? status,
    Object? completedAt = _keep,
    int? progress,
    Object? repeatFirstDate = _keep,
    Object? repeatId = _keep,
    Object? repeatReminderAt = _keep,
    Object? remindAt = _keep,
    Object? snoozedAt = _keep,
    int? focusMs,
    bool? isChecklist,
    List<ChecklistItem>? items,
    bool? isCompletedCopy,
  }) => RepeatTask(
    id: id ?? this.id,
    parentId: identical(parentId, _keep) ? this.parentId : parentId as String?,
    start: identical(start, _keep) ? this.start : start as DateTime?,
    due: identical(due, _keep) ? this.due : due as DateTime?,
    isAllDay: isAllDay ?? this.isAllDay,
    rule: identical(rule, _keep) ? this.rule : rule as String?,
    basis: identical(basis, _keep) ? this.basis : basis as String?,
    exDates: exDates ?? this.exDates,
    reminders: reminders ?? this.reminders,
    status: status ?? this.status,
    completedAt: identical(completedAt, _keep)
        ? this.completedAt
        : completedAt as DateTime?,
    progress: progress ?? this.progress,
    repeatFirstDate: identical(repeatFirstDate, _keep)
        ? this.repeatFirstDate
        : repeatFirstDate as DateTime?,
    repeatId: identical(repeatId, _keep) ? this.repeatId : repeatId as String?,
    repeatReminderAt: identical(repeatReminderAt, _keep)
        ? this.repeatReminderAt
        : repeatReminderAt as DateTime?,
    remindAt: identical(remindAt, _keep)
        ? this.remindAt
        : remindAt as DateTime?,
    snoozedAt: identical(snoozedAt, _keep)
        ? this.snoozedAt
        : snoozedAt as DateTime?,
    focusMs: focusMs ?? this.focusMs,
    isChecklist: isChecklist ?? this.isChecklist,
    items: items ?? this.items,
    isCompletedCopy: isCompletedCopy ?? this.isCompletedCopy,
  );
}

const Object _keep = Object();

/// [rule] 를 [original] 과 같은 접두어 모양(`RRULE:` 있음/없음)으로 쓴다.
String formatLike(String? original, RepeatRule rule) {
  final upper = (original ?? '').trimLeft().toUpperCase();
  final hadPrefix = upper.startsWith('RRULE:') || upper.startsWith('ERULE:');
  return rule.format(prefix: hadPrefix || original == null);
}
