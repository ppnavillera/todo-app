/// 4A-2 계약 5장 「날짜 데이터 표」(d1~d11)를 그대로 옮긴 테스트 데이터. 실행일 D = 2026-12-10 (목요일).
/// 종일은 시작 00:00, 종일 기간의 마감은 마지막 날 다음 날 00:00(배타적), 하루 종일은 마감 없음.
library;

final DateTime today = DateTime.utc(2026, 12, 10);

DateTime day(int offset, [int hour = 0]) => DateTime.utc(2026, 12, 10 + offset, hour);

class DateRowData {
  const DateRowData(
    this.name, {
    required this.start,
    this.due,
    required this.isAllDay,
    required this.todayLabel,
    required this.tomorrowLabel,
    required this.weekHeader,
    required this.weekLabel,
  });

  final String name;
  final DateTime start;
  final DateTime? due;
  final bool isAllDay;

  /// 오늘 목록 행 글자 (없으면 null = 오늘 목록에 없음). 계약 표 「오늘 목록 행」.
  final String? todayLabel;

  /// 내일 목록 행 글자 (null = 내일 목록에 없음).
  final String? tomorrowLabel;

  /// 다음 7일의 머리글 종류 (null = 목록에 없음). `overdue`·`today`·`tomorrow`·`12-15`·`12-16`.
  final String? weekHeader;

  /// 다음 7일 행 글자.
  final String? weekLabel;
}

final List<DateRowData> dateRows = [
  DateRowData('d1', start: day(-1), isAllDay: true, todayLabel: '12월 9일', tomorrowLabel: null, weekHeader: 'overdue', weekLabel: '12월 9일'),
  DateRowData('d2', start: day(0), isAllDay: true, todayLabel: '오늘', tomorrowLabel: null, weekHeader: 'today', weekLabel: '오늘'),
  DateRowData('d3', start: day(1), isAllDay: true, todayLabel: null, tomorrowLabel: '내일', weekHeader: 'tomorrow', weekLabel: '내일'),
  DateRowData('d4', start: day(1, 10), due: day(1, 11), isAllDay: false, todayLabel: null, tomorrowLabel: '내일', weekHeader: 'tomorrow', weekLabel: '내일'),
  DateRowData('d5', start: day(0), due: day(3), isAllDay: true, todayLabel: '12월 12일', tomorrowLabel: '내일', weekHeader: 'today', weekLabel: '12월 12일'),
  DateRowData('d6', start: day(0, 10), due: day(2, 10), isAllDay: false, todayLabel: '12월 12일', tomorrowLabel: '내일', weekHeader: 'today', weekLabel: '12월 12일'),
  DateRowData('d7', start: day(-2), due: day(2), isAllDay: true, todayLabel: '내일', tomorrowLabel: '내일', weekHeader: 'today', weekLabel: '내일'),
  DateRowData('d8', start: day(-3), due: day(-1), isAllDay: true, todayLabel: '12월 8일', tomorrowLabel: null, weekHeader: 'overdue', weekLabel: '12월 8일'),
  DateRowData('d9', start: day(6), isAllDay: true, todayLabel: null, tomorrowLabel: null, weekHeader: '12-16', weekLabel: '12월 16일'),
  DateRowData('d10', start: day(8), isAllDay: true, todayLabel: null, tomorrowLabel: null, weekHeader: null, weekLabel: null),
  DateRowData('d11', start: day(5), due: day(10), isAllDay: true, todayLabel: null, tomorrowLabel: null, weekHeader: '12-15', weekLabel: '12월 19일'),
];
