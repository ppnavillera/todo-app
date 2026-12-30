/// 알림 선택·사용자 정의의 화면 글 — spec.md §5.10.2 (웹 문구), 원본 캡처 `41`~`44`·`52`.
library;

import '../../core/rules/policies/policies.dart';
import '../../core/rules/reminder_time/reminder_time.dart';
import '../quick_date/date_strings.dart' show timeText;

const String pickerTitle = '알림';
const String noneRow = '없음';

/// 사용자 정의로 가는 줄 (§5.10.2 표의 웹 문구).
const String customRow = '사용자 설정';

/// 시간 지정 프리셋의 글 — [timedPresetTriggers] 와 같은 순서 [확인: 웹 기준].
const List<(String, String?)> timedPresetNames = [
  ('정각에', null),
  ('5분 일찍', null),
  ('30분 일찍', null),
  ('1시간 일찍', null),
  ('하루 일찍', null),
];

/// 종일 프리셋의 글 — [allDayPresetTriggers] 와 같은 순서 [확인: 웹 기준]. 둘째 값은 옅은 덧글.
const List<(String, String?)> allDayPresetNames = [
  ('당일에', '(09:00)'),
  ('하루 일찍', null),
  ('2일 전', null),
  ('3일 전', null),
  ('일주일 일찍', null),
];

/// 끝 기준 사용자 알림의 덧글 (새로 정함).
const String endBasisDetail = '(끝 기준)';

// 사용자 정의 (캡처 `43`·`43b`·`43c`).
const String customTitle = '기타 알림';
const String daysTab = '데이';
const String weeksTab = '-위크';
const String sameDay = '당일에';
const String am = '오전';
const String pm = '오후';
const String dayUnit = '일';
const String hourUnit = '시';
const String minuteUnit = '분';
const String daysBeforeWheelName = '며칠 전';
const String amPmWheelName = '오전오후';
const String expired = '알림이 만료되었습니다.';
const String done = '완료';

/// 기준 선택 (새로 정함, §5.10.4 조건일 때만).
const String startBasis = '시작 기준';
const String endBasis = '끝 기준';

String daysBeforeText(int days) => days == 0 ? sameDay : '$days일 전에';
String weeksBeforeText(int weeks) => weeks == 0 ? sameDay : '$weeks주 전에';

/// 「2026. 12. 24.에 오후 3:45 알림」 [확인: 원본 화면 `43`].
String previewText(DateTime at) =>
    '${at.year}. ${at.month}. ${at.day}.에 ${timeText(at)} 알림';

/// 한도 안내 — 원본 문구 [확인: 원본 화면 `44`]. 결제 단추는 두지 않는다. 더 늘릴 수 없으면 앞의 두 문장만 쓴다.
String limitMessage({required int limit, required int proLimit}) {
  const reached = '죄송합니다. 알림의 개수 제한에 도달했습니다.';
  return limit < proLimit
      ? '$reached 지금 업그레이드하여 할 일마다 최대 $proLimit개의 알림을 추가하세요.'
      : reached;
}

/// 알림 한 줄의 글: (이름, 옅은 덧글).
(String, String?) reminderParts(
  ReminderTrigger trigger, {
  required bool isAllDay,
}) {
  final words = _offsetWords(trigger);
  if (trigger.relatedEnd) {
    return words == null
        ? (reminderEndLineLabel, null)
        : (words, endBasisDetail);
  }
  final presets = isAllDay ? allDayPresetTriggers : timedPresetTriggers;
  for (var i = 0; i < presets.length; i++) {
    if (ReminderTrigger.parse(presets[i]).sameAs(trigger)) {
      return (isAllDay ? allDayPresetNames : timedPresetNames)[i];
    }
  }
  final parts = isAllDay ? allDayParts(trigger) : null;
  if (parts != null) {
    final days = parts.daysBefore;
    final clock =
        '(${_two(parts.minuteOfDay ~/ 60)}:${_two(parts.minuteOfDay % 60)})';
    final name = days == 0
        ? sameDay
        : (days % 7 == 0 ? '${days ~/ 7}주 전' : '$days일 전');
    return (name, clock);
  }
  return (words ?? timedPresetNames.first.$1, null);
}

/// 접근성 이름: 보이는 글 그대로.
String reminderName(ReminderTrigger trigger, {required bool isAllDay}) {
  final (name, detail) = reminderParts(trigger, isAllDay: isAllDay);
  return detail == null ? name : '$name $detail';
}

/// 「1시간 30분 일찍」·「30분 뒤」. 어긋남이 없으면 null.
String? _offsetWords(ReminderTrigger trigger) {
  final words = [
    for (final (value, unit) in [
      (trigger.years, '년'),
      (trigger.months, '개월'),
      (trigger.weeks, '주'),
      (trigger.days, '일'),
      (trigger.hours, '시간'),
      (trigger.minutes, '분'),
      (trigger.seconds, '초'),
    ])
      if (value != null && value != 0) '$value$unit',
  ];
  return words.isEmpty
      ? null
      : '${words.join(' ')} ${trigger.before ? '일찍' : '뒤'}';
}

String _two(int value) => value.toString().padLeft(2, '0');

/// 웹의 알림 선택 창에 적는 한계 (B-flutter §4.1, ITEM-183 원문).
const String webOpenTabNotice = '웹은 탭이 열려 있을 때만 알림';

/// 못 울린 알림의 본문 (§5.10.5 뒤, 원본 기기 알림 기록. 5C 계약 D-다). 보통 알림은 본문이 없다.
const String missedReminderBody = '놓친 할일';

/// 알림 권한·채널이 꺼진 채 알림을 저장했다 (5C 계약 3장, 새로 정함).
const String notificationsOffNotice = '알림이 꺼져 있습니다. 기기 설정에서 켜 주세요.';

/// 정확한 알람 권한을 묻기 전 (5C 계약 3장, 새로 정함).
const String exactAlarmAsk = '정확한 시각에 알림을 받으려면 「알람 및 리마인더」 권한이 필요합니다.';
const String exactAlarmOpenSettings = '설정 열기';
const String exactAlarmLater = '나중에';

/// 정확한 알람이 거부됨 (5C 계약 3장, 새로 정함). 계정마다 한 번.
const String exactAlarmLateNotice = '정확한 알람이 꺼져 있어 알림이 늦게 울릴 수 있습니다.';

/// 로그인이 풀린 채 알림이나 「완료」를 눌렀다 (5C 계약 3장, 새로 정함).
const String tapSignInNotice = '로그인한 뒤 다시 시도해 주세요.';

/// 누른 알림의 할 일이 지워졌거나 없다 (5C 계약 3장, 새로 정함).
const String tapGoneNotice = '지워진 할 일입니다.';

/// 기기 설정에 보이는 알림 채널 이름 (새로 정함).
const String reminderChannelName = '할 일 알림';
