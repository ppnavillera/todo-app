/// 달력 시트·지속 시간·빠른 지정 팝업의 화면 글 (spec §5.6, 원본 캡처 `29`~`34`·`59b`). 날짜 글자는 `intl` 을 직접 쓰지 않고 만든다.
library;

import '../../app/screen_strings.dart' show weekdayShortNames;

const String dateTab = '날짜';
const String durationTab = '지속 시간';
const String previousMonth = '이전 달';
const String nextMonth = '다음 달';

/// 달력의 요일 머리글 — 일요일 시작 [확인: 원본 화면 `29`].
const List<String> calendarWeekdays = ['일', '월', '화', '수', '목', '금', '토'];

/// 「12월」, 올해가 아니면 「2027년 2월」.
String monthTitle(DateTime month, int currentYear) => month.year == currentYear
    ? '${month.month}월'
    : '${month.year}년 ${month.month}월';

String dayName(DateTime day) => '${day.month}월 ${day.day}일';

/// 옅은 회차 표시가 있는 칸의 접근성 이름.
String repeatDayName(DateTime day) => '${dayName(day)}, 반복 예정';

/// 「오후 4:00」 (12시간제).
String timeText(DateTime wall) {
  final hour = wall.hour % 12 == 0 ? 12 : wall.hour % 12;
  final half = wall.hour < 12 ? '오전' : '오후';
  return '$half $hour:${wall.minute.toString().padLeft(2, '0')}';
}

/// 「09:00」 (빠른 지정의 시각 칸).
String clockText(int minuteOfDay) =>
    '${(minuteOfDay ~/ 60).toString().padLeft(2, '0')}:${(minuteOfDay % 60).toString().padLeft(2, '0')}';

const String timeRow = '시간';
const String reminderRow = '알림';
const String clearReminders = '알림 지우기';
const String repeatRow = '반복';
const String repeatEndRow = '반복 종료';
const String noneValue = '없음';
const String clearTime = '시간 지우기';
const String clearRepeat = '반복 지우기';
const String clearRepeatEnd = '반복 종료 지우기';

/// 시트 아래 단추의 보이는 글과 접근성 이름 (상세의 할 일 삭제와 겹치지 않게).
const String deleteButton = '삭제';
const String deleteDateName = '날짜 삭제';

// 빠른 추가에서 연 시트의 단추 (§5.7).
const String quickToday = '오늘';
const String quickTomorrow = '내일';
const String quickNextMonday = '다음 월요일';
const String quickThisEvening = '오늘 저녁';

// 빠른 지정 팝업 (§5.6, 캡처 `31`).
const String pickDate = '날짜 선택';
const String skipRepeat = '반복 건너뛰기';
const String noTime = '시각 없음';

/// 상대 시간 칸: 「+60분」·「−10분」 (빼기는 U+2212).
String relativeText(int minutes) =>
    minutes < 0 ? '−${-minutes}분' : '+$minutes분';

/// 모드 전환 단추 (새로 정함, 사람 결정).
const String toAdvancedMode = '고급 모드로 전환하기';
const String toBasicMode = '기본 모드로 전환하기';

// 지속 시간 탭 (캡처 `34`).
const String dateCard = '날짜';
const String timeCard = '시간';
const String startDateName = '시작 날짜';
const String endDateName = '끝 날짜';
const String startTimeName = '시작 시간';
const String endTimeName = '끝 시간';
const String allDaySwitch = '하루 종일';
const String endBeforeStart = '끝이 시작보다 빠릅니다.';

/// 잠긴 탭의 안내 (새로 정함). 낱말 가운데서 줄이 바뀌지 않게 문장 사이에서 바꾼다.
const String proRequired = 'Pro 기능입니다.\n설정의 「Pro 사용」을 켜면 쓸 수 있습니다.';
const String openSettings = '설정 열기';

/// 「12월 24일 (목)」, 올해가 아니면 앞에 해.
String durationDayText(DateTime day, int currentYear) {
  final year = day.year == currentYear ? '' : '${day.year}년 ';
  return '$year${dayName(day)} (${weekdayShortNames[day.weekday - 1]})';
}

/// 「지속 시간: 1시간」·「지속 시간: 3일」 (원본은 영어 「1 hour」).
String durationLength(Duration length, {required bool allDay}) {
  if (allDay) {
    return '지속 시간: ${length.inDays}일';
  }
  final parts = [
    if (length.inDays > 0) '${length.inDays}일',
    if (length.inHours % 24 > 0) '${length.inHours % 24}시간',
    if (length.inMinutes % 60 > 0) '${length.inMinutes % 60}분',
  ];
  return '지속 시간: ${parts.isEmpty ? '0분' : parts.join(' ')}';
}

// 시각 창 (캡처 `33`·`68`). 단추 이름은 새로 정함.
const String am = '오전';
const String pm = '오후';
const String hourName = '시';
const String minuteName = '분';
const String amPmName = '오전 오후';
const String dialName = '시계';
const String useWheels = '휠로 입력';
const String useDial = '시계판으로 입력';
