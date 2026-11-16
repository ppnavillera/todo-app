/// 하루 열 뷰의 배치 — spec.md §5.13.5 [확인]. B-flutter.md §2.
///
/// 세로 위치·높이, 칩 정렬, 겹치는 일정 나누기, 새 일정 미리보기. 최소 높이·좌우 여백 같은 [미확인] 값은 이번에는 **인자로만** 받는다
/// (값이 처음 생기는 7단계 캘린더 화면에서 `policies.dart` 에 상수로 둔다). 압축 시간 범위 모드는 만들지 않는다 (정책: 압축 없음).
library;

import '../policies/policies.dart';
import '../time/wall_clock.dart';

/// §5.13.5 [확인] 아래 끝 보정 −2dp.
const double bottomTrimDp = 2;

/// §5.13.5 [확인] 배치 후 칩의 좌우를 안쪽으로 줄이는 dp.
const double sideTrimDp = 1;

/// 새 일정 미리보기에서 끝 시각이 없을 때 쓰는 길이 [확인] (분).
const int previewDefaultMinutes = 15;

class ChipSource {
  const ChipSource({
    required this.id,
    required this.start,
    this.end,
    this.isAllDay = false,
    this.title = '',
    this.sendToBack = false,
    this.flagOff = false,
  });

  final String id;
  final DateTime start;

  /// 끝(마감). 없으면 시작과 같게 본다.
  final DateTime? end;
  final bool isAllDay;
  final String title;

  /// 정렬 (1) 「특정 종류의 항목을 뒤로」의 대상인가 (종류의 뜻 [미확인]).
  final bool sendToBack;

  /// 정렬 (5) 「다른 표시 하나가 꺼진 항목을 앞으로」의 대상인가 (뜻 [미확인]).
  final bool flagOff;
}

/// 칩의 세로 위치. [bottomRaw] 는 −2dp 보정 전, [bottom] 은 보정 후 `max(계산값 − 2dp, 위 + 최소 높이)`.
class ChipVertical {
  const ChipVertical({
    required this.top,
    required this.bottomRaw,
    required this.bottom,
  });

  final double top;
  final double bottomRaw;
  final double bottom;
}

/// 세로 위치와 높이 (§5.13.5). [day] 는 이 열의 날짜(그 날 0시).
///
/// - 1분 높이 = 시간 높이 ÷ 60. 위 = 그날 안에서 시작한 분 × 1분 높이 (전날 시작이면 0).
/// - 아래: 같은 날 끝나면 끝난 분까지, 다음 날 끝나면 1440 + min(끝난 분, 30), 그보다 늦으면 1470 (`chipOver24hBottomMinute`).
/// - 보정: `max(계산값 − 2dp, 위 + 최소 높이)`.
ChipVertical chipVertical(
  ChipSource chip, {
  required DateTime day,
  required double hourHeight,
  required double minHeight,
  bool trim = true,
}) {
  final minuteHeight = hourHeight / 60;
  final dayStart = startOfDay(day);
  final startsBefore = chip.start.isBefore(dayStart);
  final startMinute = startsBefore
      ? 0
      : chip.start.hour * 60 + chip.start.minute;
  final top = startMinute * minuteHeight;
  final end = chip.end ?? chip.start;
  final endDayDiff = daysBetween(dayStart, end);
  final endMinute = end.hour * 60 + end.minute;
  final int bottomMinute;
  if (endDayDiff <= 0) {
    bottomMinute = endMinute;
  } else if (endDayDiff == 1) {
    bottomMinute =
        minutesPerDay +
        (endMinute < 30 ? endMinute : 30); // 1440 + min(끝난 분, 30) — §5.13.5 [확인], policies 값과 무관
  } else {
    bottomMinute = chipOver24hBottomMinute;
  }
  final raw = bottomMinute * minuteHeight;
  var bottom = raw;
  if (trim) {
    final trimmed = raw - bottomTrimDp;
    final floor = top + minHeight;
    bottom = trimmed > floor ? trimmed : floor;
  }
  return ChipVertical(top: top, bottomRaw: raw, bottom: bottom);
}

/// 칩 정렬 (위에서부터 차례로 비교) [확인]: (1) 특정 종류를 뒤로 — 뜻 [미확인]이라 같다고 본다 (`chipSortOneFiveSame`).
/// (2) 종일 항목을 앞으로 [추정]. (3) 시작 시각이 이른 순. (4) 길이(끝 − 시작)가 긴 순. (5) 뜻 [미확인] — 같다고 봄.
/// (6) 제목 사전순.
List<ChipSource> sortChips(Iterable<ChipSource> chips, {bool oneFiveSame = chipSortOneFiveSame}) {
  final list = chips.toList();
  int cmp(ChipSource a, ChipSource b) {
    // (1) 특정 종류를 뒤로 — 뜻 [미확인]이라 정책 `chipSortOneFiveSame`(기본 true)이면 비교에서 같다고 본다.
    if (!oneFiveSame && a.sendToBack != b.sendToBack) return a.sendToBack ? 1 : -1;
    if (a.isAllDay != b.isAllDay) return a.isAllDay ? -1 : 1; // (2)
    final c3 = a.start.compareTo(b.start); // (3)
    if (c3 != 0) return c3;
    final la = (a.end ?? a.start).difference(a.start);
    final lb = (b.end ?? b.start).difference(b.start);
    final c4 = lb.compareTo(la); // (4) 긴 순
    if (c4 != 0) return c4;
    if (!oneFiveSame && a.flagOff != b.flagOff) return a.flagOff ? -1 : 1; // (5) 꺼진 항목을 앞으로 [미확인]
    return a.title.compareTo(b.title); // (6)
  }

  final indexed = [for (var i = 0; i < list.length; i++) (i, list[i])];
  indexed.sort((x, y) {
    final c = cmp(x.$2, y.$2);
    return c != 0 ? c : x.$1.compareTo(y.$1);
  });
  return [for (final e in indexed) e.$2];
}

/// 배치 입력/출력: 세로 위치가 정해진 칩.
class PlacedChip {
  const PlacedChip({
    required this.id,
    required this.top,
    required this.bottom,
    this.left = 0,
    this.width = 0,
    this.startColumn = 0,
    this.endColumn = 0,
    this.columns = 1,
  });

  final String id;
  final double top;
  final double bottom;
  final double left;
  final double width;
  final int startColumn;
  final int endColumn;
  final int columns;

  double get height => bottom - top;

  PlacedChip copyWith({
    double? bottom,
    double? left,
    double? width,
    int? startColumn,
    int? endColumn,
    int? columns,
  }) => PlacedChip(
    id: id,
    top: top,
    bottom: bottom ?? this.bottom,
    left: left ?? this.left,
    width: width ?? this.width,
    startColumn: startColumn ?? this.startColumn,
    endColumn: endColumn ?? this.endColumn,
    columns: columns ?? this.columns,
  );
}

/// 겹침 판정은 사각형 교차 — 면적이 0보다 클 때만 (맞닿은 칩은 겹치지 않는다, Q42).
bool _overlaps(PlacedChip a, PlacedChip b) =>
    a.top < b.bottom && b.top < a.bottom;

/// 겹치는 일정 나누기 [확인] 1~4 + 배치 후 보정. [chips] 는 이미 정렬된 순서(목록을 한 번만 훑는다). [totalWidth] 는 열 너비(정수).
///
/// 1. 아직 배치하지 않은 칩 하나를 기준으로 목록을 한 번 훑으며, 그때까지 모인 영역과 겹치는 칩을 차례로 묶음에 넣는다. 겹치는 칩이 없으면 열 전체 너비.
/// 2. 묶음 안의 칩을 차례로 첫 번째로 겹치지 않는 열에 넣는다. 맞는 열이 없으면 새 열을 만들고 모든 열 너비를 「전체 너비 ÷ 열 수」(정수 나눗셈)로 다시 나눈다.
/// 3. 칩마다 시작 열, 끝 열, 전체 열 수를 남긴다.
/// 4. 칩 오른쪽에 겹치지 않는 열이 이어지면 그 열들까지 넓힌다.
///
/// 마지막에 좌우를 1dp 씩 안쪽으로 줄인다. 아래 끝 2 단위 줄이기는 [chipVertical] 의 −2dp 보정과 같은 처리로 보여 **한 번만** 적용한다
/// (정책 `chipBottomTrimAppliedOnce`, Q44). [trimAppliedOnce] 가 false 면 여기서 한 번 더 줄인다.
List<PlacedChip> layoutChips(
  List<PlacedChip> chips, {
  required int totalWidth,
  double sidePadding = 0,
  bool trimAppliedOnce = chipBottomTrimAppliedOnce,
}) {
  final remaining = List<PlacedChip>.of(chips);
  final result = <PlacedChip>[];
  while (remaining.isNotEmpty) {
    final group = <PlacedChip>[remaining.removeAt(0)];
    var i = 0;
    while (i < remaining.length) {
      if (group.any((g) => _overlaps(g, remaining[i]))) {
        group.add(remaining.removeAt(i));
      } else {
        i++;
      }
    }
    result.addAll(_layoutGroup(group, totalWidth));
  }
  // 배치 후 보정.
  return [
    for (final c in result)
      c.copyWith(
        left: c.left + sideTrimDp + sidePadding,
        width: c.width - 2 * sideTrimDp - 2 * sidePadding,
        bottom: trimAppliedOnce ? c.bottom : c.bottom - bottomTrimDp,
      ),
  ];
}

List<PlacedChip> _layoutGroup(List<PlacedChip> group, int totalWidth) {
  if (group.length == 1) {
    return [
      group.single.copyWith(
        left: 0,
        width: totalWidth.toDouble(),
        startColumn: 0,
        endColumn: 0,
        columns: 1,
      ),
    ];
  }
  final columns = <List<PlacedChip>>[];
  final colOf = <PlacedChip, int>{};
  for (final chip in group) {
    var placed = -1;
    for (var c = 0; c < columns.length; c++) {
      if (!columns[c].any((o) => _overlaps(o, chip))) {
        placed = c;
        break;
      }
    }
    if (placed < 0) {
      columns.add([]);
      placed = columns.length - 1;
    }
    columns[placed].add(chip);
    colOf[chip] = placed;
  }
  final count = columns.length;
  final colWidth = totalWidth ~/ count; // 정수 나눗셈
  return [
    for (final chip in group)
      () {
        final start = colOf[chip]!;
        var end = start;
        // 오른쪽에 겹치지 않는 열이 이어지면 그 열들까지 넓힌다.
        while (end + 1 < count &&
            !columns[end + 1].any((o) => _overlaps(o, chip))) {
          end++;
        }
        return chip.copyWith(
          left: (start * colWidth).toDouble(),
          width: ((end - start + 1) * colWidth).toDouble(),
          startColumn: start,
          endColumn: end,
          columns: count,
        );
      }(),
  ];
}

/// 새 일정 미리보기 (§5.13.5). 고른 시작·끝 중 **이른 시각**을 기준으로 놓는다. 위치 = (시 + 분 ÷ 60) × 시간 높이,
/// 높이 = max(길이(분) ÷ 60 × 시간 높이, 최소 높이), 끝 시각이 없으면 15분. 고른 날짜가 이 열 날짜와 다르면 위치를 바꾸지 않는다(null).
({double top, double height})? previewRect({
  required DateTime start,
  DateTime? end,
  required DateTime columnDay,
  required double hourHeight,
  required double minHeight,
}) {
  final earliest = (end != null && end.isBefore(start)) ? end : start;
  if (daysBetween(columnDay, earliest) != 0) {
    return null;
  }
  final top = (earliest.hour + earliest.minute / 60) * hourHeight;
  final minutes = end == null
      ? previewDefaultMinutes
      : end.difference(start).inMinutes.abs();
  final height = minutes / 60 * hourHeight;
  return (top: top, height: height > minHeight ? height : minHeight);
}
