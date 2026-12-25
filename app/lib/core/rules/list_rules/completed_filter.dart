/// 「완료」·「계획 취소」 목록의 필터와 기간 계산 — spec.md F13 1·§5.11.3 / 6B 계약 D12·결B5. 순수 Dart.
///
/// 날짜는 모두 앱 시간대의 **벽시계 값**(`wall_clock.dart`)이다. 시간대·서머타임 변환은 부르는 쪽이 `wallOf` 로 먼저 한다.
library;

import '../policies/policies.dart';
import '../quick_date/quick_date.dart';
import '../time/wall_clock.dart';
import 'list_kind.dart';
import 'menu_model.dart';

/// `6-09` [확인: 원본 화면] 「날짜」 탭의 줄 순서.
enum CompletedDateKind { all, thisWeek, lastWeek, thisMonth, custom }

/// [start] 이상 [end] 미만 (둘 다 0시).
class DayRange {
  const DayRange(this.start, this.end);

  final DateTime start;
  final DateTime end;

  /// 화면에 보이는 첫날·마지막 날 (「12월 20일 - 12월 26일」).
  DateTime get firstDay => start;
  DateTime get lastDay => addDays(end, -1);

  bool contains(DateTime wall) => !wall.isBefore(start) && wall.isBefore(end);
}

/// 기간의 범위. 「전체」는 null. 「이번 주」·「지난주」는 [weekStart] 부터 7일 (`6-09`: 일요일 시작 [확인: 원본 화면]).
/// 「사용자 설정」은 [customFrom]·[customTo] 의 날짜를 **양 끝 모두 포함**하며 거꾸로 주면 바꿔 읽는다.
DayRange? completedDateRange(
  CompletedDateKind kind, {
  required DateTime today,
  DateTime? customFrom,
  DateTime? customTo,
  WeekStartDay weekStart = defaultWeekStartDay,
}) {
  final base = startOfDay(today);
  switch (kind) {
    case CompletedDateKind.all:
      return null;
    case CompletedDateKind.thisWeek:
    case CompletedDateKind.lastWeek:
      var first = weekdayOfWeek(base, weekStart, weekStart.weekday);
      if (kind == CompletedDateKind.lastWeek) {
        first = addDays(first, -7);
      }
      return DayRange(first, addDays(first, 7));
    case CompletedDateKind.thisMonth:
      return DayRange(
        DateTime.utc(base.year, base.month),
        DateTime.utc(base.year, base.month + 1),
      );
    case CompletedDateKind.custom:
      if (customFrom == null || customTo == null) {
        throw ArgumentError('사용자 설정 기간은 시작과 끝이 모두 필요합니다.');
      }
      var from = startOfDay(customFrom);
      var to = startOfDay(customTo);
      if (to.isBefore(from)) {
        (from, to) = (to, from);
      }
      return DayRange(from, addDays(to, 1));
  }
}

/// 필터 창의 값. 앱이 살아 있는 동안 유지한다 ([completedFilterKeptWhileRunning]).
class CompletedFilter {
  const CompletedFilter({
    this.date = CompletedDateKind.all,
    this.customFrom,
    this.customTo,
    this.listIds = const {},
    this.groupIds = const {},
  });

  final CompletedDateKind date;
  final DateTime? customFrom;
  final DateTime? customTo;

  /// 「목록」 탭에서 고른 목록과 폴더.
  final Set<String> listIds;
  final Set<String> groupIds;
}

/// 고른 목록·폴더를 목록 ID 로 편다. null = 거르지 않음(모든 목록).
///
/// §5.11.3 [확인] 폴더는 그 안의 목록 모두, 찾을 수 없는 목록은 건너뛴다. **아무것도 안 골랐으면** 모든 목록
/// ([completedEmptyListFilterMeansAll]). 골랐는데 남는 목록이 없으면(빈 폴더·지워진 목록) 빈 집합이라 아무것도 없다.
Set<String>? filterListIds(
  CompletedFilter filter,
  Iterable<MenuListRow> lists,
) {
  if (filter.listIds.isEmpty && filter.groupIds.isEmpty) {
    return completedEmptyListFilterMeansAll ? null : const {};
  }
  return {
    for (final l in lists)
      if (filter.listIds.contains(l.id) ||
          (l.groupId != null && filter.groupIds.contains(l.groupId)))
        l.id,
  };
}

/// 「완료」([ListScreen.completed])·「계획 취소」([ListScreen.abandoned]) 화면의 줄. 닫은 시각이 늦은 것부터(없으면 맨 뒤).
///
/// 휴지통·노트·보관 목록의 것, 삭제 대기 중인 것([hiddenIds])은 뺀다. 「계획 취소」는 **목록 필터만** 쓴다 (§5.11.3 [확인]).
List<MenuTaskRow> closedListRows(
  ListScreen screen, {
  required Iterable<MenuTaskRow> tasks,
  required Iterable<MenuListRow> lists,
  required DateTime today,
  CompletedFilter filter = const CompletedFilter(),
  WeekStartDay weekStart = defaultWeekStartDay,
  Set<String> hiddenIds = const {},
}) {
  final status = switch (screen) {
    ListScreen.completed => 2,
    ListScreen.abandoned => -1,
    ListScreen.trash ||
    ListScreen.general => throw ArgumentError.value(screen, 'screen'),
  };
  final range = screen == ListScreen.completed
      ? completedDateRange(
          filter.date,
          today: today,
          customFrom: filter.customFrom,
          customTo: filter.customTo,
          weekStart: weekStart,
        )
      : null;
  final open = {
    for (final l in lists)
      if (!l.isClosed) l.id,
  };
  final chosen = filterListIds(filter, lists);
  final rows = [
    for (final t in tasks)
      if (t.status == status &&
          t.deletedAt == null &&
          !t.isNote &&
          !hiddenIds.contains(t.id) &&
          open.contains(t.listId) &&
          (chosen == null || chosen.contains(t.listId)) &&
          (range == null ||
              (t.completedAtWall != null &&
                  range.contains(t.completedAtWall!))))
        t,
  ];
  rows.sort(compareClosedRows);
  return rows;
}

/// 닫은 시각 내림차순, 없는 것은 맨 뒤, 같으면 ID.
int compareClosedRows(MenuTaskRow a, MenuTaskRow b) {
  final at = a.completedAtWall;
  final bt = b.completedAtWall;
  if (at == null || bt == null) {
    if (at != bt) {
      return at == null ? 1 : -1;
    }
    return a.id.compareTo(b.id);
  }
  final byTime = bt.compareTo(at);
  return byTime != 0 ? byTime : a.id.compareTo(b.id);
}
