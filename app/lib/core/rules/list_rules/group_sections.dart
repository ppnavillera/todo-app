/// 그룹 묶음 만들기 — 정렬된 할 일 줄을 그룹 기준(날짜·작성 날짜·태그·우선순위·목록)에 따라 머리글 구간으로 나눈다
/// (spec §5.11.9, Q41 「4단계 계약에서 정함」, Q95 (4)(5), 4A-2 계약 H-d·K2).
///
/// 구간 안의 줄 순서는 **들어온 순서 그대로**다 (정렬은 호출하는 쪽이 `sort_group.dart` 로 먼저 한다). 머리글은 값으로 돌려주고
/// 글자는 [sectionHeaderText] 가 만든다. 글자 중 [추정] 표시인 것(「기한 초과」·「날짜 없음」·「태그 없음」·날짜 꼴)은 `policies.dart`,
/// 캡처 근거 문구(「{요일}, 오늘」·「{요일}, 내일」·우선순위 이름·요일 이름)는 화면 쪽 `screen_strings.dart` 에서 [HeaderTexts] 로 받는다.
/// 개수는 줄 수에 **접힌 하위 할 일**의 수를 더한 값이다 (Q83 10).
library;

import '../policies/policies.dart';
import '../time/wall_clock.dart';
import 'task_date_label.dart';

/// 묶는 기준. 「없음」·「사용자 설정」은 묶지 않으므로(머리글 없음, [groupCustomBehavesAsNone]) 이 파일을 부르지 않는다.
enum GroupBasis { date, createdDate, tag, priority, list }

/// 날짜 묶음의 보기 종류.
enum GroupView {
  /// 일반 목록·오늘·전체·태그·폴더 보기: 행 날짜의 날로 묶는다. 지난 날짜도 그 날짜 머리글 (Q95 (7) ①).
  general,

  /// 내일 목록: 모든 행이 내일이라 머리글 하나다 (H-a).
  tomorrow,

  /// 다음 7일: 그 목록에 들어온 날짜로 묶는다 (H-d).
  week,
}

enum SectionKind {
  overdue,
  day,
  noDate,
  createdDay,
  tag,
  noTag,
  priority,
  list,
}

/// 구간 머리글. [key] 가 같으면 같은 머리글이다 (접힘 상태를 기억하는 열쇠).
class SectionHeader {
  const SectionHeader._(
    this.kind, {
    this.day,
    this.name,
    this.priority,
    this.id,
  });

  const SectionHeader.overdue() : this._(SectionKind.overdue);
  const SectionHeader.noDate() : this._(SectionKind.noDate);
  const SectionHeader.noTag() : this._(SectionKind.noTag);
  SectionHeader.day(DateTime day) : this._(SectionKind.day, day: day);
  SectionHeader.createdDay(DateTime day)
    : this._(SectionKind.createdDay, day: day);
  const SectionHeader.tag(String name) : this._(SectionKind.tag, name: name);
  const SectionHeader.priority(int priority)
    : this._(SectionKind.priority, priority: priority);
  const SectionHeader.list({required String id, required String name})
    : this._(SectionKind.list, id: id, name: name);

  final SectionKind kind;

  /// `day`·`createdDay` 의 그 날 0시.
  final DateTime? day;

  /// `tag`·`list` 의 이름.
  final String? name;

  /// `priority` 의 단계 값(5·3·1·0).
  final int? priority;

  /// `list` 의 목록 ID.
  final String? id;

  String get key => switch (kind) {
    SectionKind.overdue => 'overdue',
    SectionKind.noDate => 'noDate',
    SectionKind.noTag => 'noTag',
    SectionKind.day => 'day:${_dayKey(day!)}',
    SectionKind.createdDay => 'created:${_dayKey(day!)}',
    SectionKind.tag => 'tag:${name!}',
    SectionKind.priority => 'priority:$priority',
    SectionKind.list => 'list:${id!}',
  };

  static String _dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  bool operator ==(Object other) => other is SectionHeader && other.key == key;

  @override
  int get hashCode => key.hashCode;

  @override
  String toString() => 'SectionHeader($key)';
}

/// 묶을 할 일 한 줄. 정렬에 쓰는 `SortableTask` 와 별개로, 묶음에 필요한 값만 담는다 ([id] 로 짝을 맞춘다).
class GroupItem {
  const GroupItem({
    required this.id,
    this.startAt,
    this.dueAt,
    this.isAllDay = false,
    this.createdAt,
    this.tags = const [],
    this.priority = 0,
    this.listId = '',
    this.listName = '',
    this.collapsedChildCount = 0,
  });

  final String id;
  final DateTime? startAt;
  final DateTime? dueAt;
  final bool isAllDay;
  final DateTime? createdAt;
  final List<String> tags;

  /// 0·1·3·5 (저장 값). 5 이상 / 3 이상 / 1 이상 / 0 으로 묶는다 (spec §4.5).
  final int priority;
  final String listId;
  final String listName;

  /// 접힌 하위 할 일의 수 (머리글 개수에만 센다, Q83 10).
  final int collapsedChildCount;
}

/// 구간 하나: 머리글, 줄들, 머리글에 보이는 개수.
class GroupSection {
  const GroupSection(this.header, this.items);

  final SectionHeader header;
  final List<GroupItem> items;

  /// 줄 수 + 접힌 하위 할 일 수.
  int get count =>
      items.fold(0, (sum, item) => sum + 1 + item.collapsedChildCount);
}

/// 우선순위 값 → 머리글 단계 (5 이상 / 3 이상 / 1 이상 / 0). spec §4.5.
int priorityStep(int priority) => priority >= 5
    ? 5
    : priority >= 3
    ? 3
    : priority >= 1
    ? 1
    : 0;

/// [items] 를 [basis] 로 묶는다. 구간 순서:
/// - 날짜: 기한 초과(다음 7일만) → 날짜 오름차순 → 날짜 없음(맨 뒤). 지난 날짜는 일반 보기에서 자기 날짜 머리글이다.
/// - 작성 날짜: 날짜 순(기본 오름 = 오래된 날이 먼저, 작성 날짜 칩은 기본 방향 고정, Q41), 값이 없으면 날짜 없음(맨 뒤).
/// - 태그: 이름 순(대소문자 무시), 태그 없음 맨 뒤. 태그가 여럿인 할 일은 각 태그 구간에 나온다.
/// - 우선순위: 높음(5) → 중간(3) → 낮음(1) → 없음(0), 빈 구간은 없다 (정렬은 큰 값이 앞 [확인]).
/// - 목록: [listOrder] 순서, 그 밖의 목록은 이름 순.
/// [descending] 은 날짜·작성 날짜 구간의 방향만 뒤집는다(「기한 초과」는 항상 맨 앞, 「날짜 없음」은 항상 맨 뒤).
List<GroupSection> groupSections(
  List<GroupItem> items,
  GroupBasis basis, {
  required DateTime today,
  GroupView view = GroupView.general,
  List<String> listOrder = const [],
  bool descending = false,
  bool overdueTogether = weekOverdueGroupedTogether,
  bool spanningAtToday = weekSpanningGroupDay,
}) {
  final base = startOfDay(today);
  return switch (basis) {
    GroupBasis.date => _byDate(
      items,
      base,
      view,
      descending,
      overdueTogether,
      spanningAtToday,
    ),
    GroupBasis.createdDate => _byCreated(items, descending),
    GroupBasis.tag => _byTag(items),
    GroupBasis.priority => _byPriority(items),
    GroupBasis.list => _byList(items, listOrder),
  };
}

List<GroupSection> _byDate(
  List<GroupItem> items,
  DateTime today,
  GroupView view,
  bool descending,
  bool overdueTogether,
  bool spanningAtToday,
) {
  final overdue = <GroupItem>[];
  final noDate = <GroupItem>[];
  final byDay = <DateTime, List<GroupItem>>{};
  for (final item in items) {
    final rowDate = rowDateOf(
      start: item.startAt,
      due: item.dueAt,
      isAllDay: item.isAllDay,
    );
    if (rowDate == null) {
      noDate.add(item);
      continue;
    }
    if (view == GroupView.tomorrow) {
      byDay.putIfAbsent(addDays(today, 1), () => []).add(item);
      continue;
    }
    if (view == GroupView.week) {
      if (overdueTogether && rowDate.isBefore(today)) {
        overdue.add(item);
        continue;
      }
      byDay
          .putIfAbsent(
            _weekDay(item, rowDate, today, spanningAtToday),
            () => [],
          )
          .add(item);
      continue;
    }
    byDay.putIfAbsent(rowDate, () => []).add(item);
  }
  final days = byDay.keys.toList()..sort();
  if (descending) {
    days.setAll(0, days.reversed.toList());
  }
  return [
    if (overdue.isNotEmpty)
      GroupSection(const SectionHeader.overdue(), overdue),
    for (final d in days) GroupSection(SectionHeader.day(d), byDay[d]!),
    if (noDate.isNotEmpty) GroupSection(const SectionHeader.noDate(), noDate),
  ];
}

/// 다음 7일의 묶는 날 (H-d): 이미 시작했고 아직 안 끝난 할 일은 오늘, 시작이 오늘 이후면 시작 날짜. 시작이 없으면 행 날짜.
/// 지난 미완료를 한데 모으지 않는 갈래(`overdueTogether` false)면 행 날짜가 오늘보다 앞이어도 그 날짜 그대로다.
DateTime _weekDay(
  GroupItem item,
  DateTime rowDate,
  DateTime today,
  bool spanningAtToday,
) {
  final start = item.startAt == null ? null : startOfDay(item.startAt!);
  if (!spanningAtToday || start == null) {
    return rowDate;
  }
  return start.isBefore(today) && !rowDate.isBefore(today) ? today : start;
}

List<GroupSection> _byCreated(List<GroupItem> items, bool descending) {
  final noDate = <GroupItem>[];
  final byDay = <DateTime, List<GroupItem>>{};
  for (final item in items) {
    final created = item.createdAt;
    if (created == null) {
      noDate.add(item);
    } else {
      byDay.putIfAbsent(startOfDay(created), () => []).add(item);
    }
  }
  final days = byDay.keys.toList()..sort();
  if (descending) {
    days.setAll(0, days.reversed.toList());
  }
  return [
    for (final d in days) GroupSection(SectionHeader.createdDay(d), byDay[d]!),
    if (noDate.isNotEmpty) GroupSection(const SectionHeader.noDate(), noDate),
  ];
}

List<GroupSection> _byTag(List<GroupItem> items) {
  final noTag = <GroupItem>[];
  final byTag = <String, List<GroupItem>>{};
  for (final item in items) {
    if (item.tags.isEmpty) {
      noTag.add(item);
      continue;
    }
    for (final tag in item.tags) {
      byTag.putIfAbsent(tag, () => []).add(item);
    }
  }
  final names = byTag.keys.toList()
    ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return [
    for (final n in names) GroupSection(SectionHeader.tag(n), byTag[n]!),
    if (noTag.isNotEmpty) GroupSection(const SectionHeader.noTag(), noTag),
  ];
}

List<GroupSection> _byPriority(List<GroupItem> items) {
  final byStep = <int, List<GroupItem>>{};
  for (final item in items) {
    byStep.putIfAbsent(priorityStep(item.priority), () => []).add(item);
  }
  return [
    for (final step in const [5, 3, 1, 0])
      if (byStep[step] != null)
        GroupSection(SectionHeader.priority(step), byStep[step]!),
  ];
}

List<GroupSection> _byList(List<GroupItem> items, List<String> listOrder) {
  final byList = <String, List<GroupItem>>{};
  final names = <String, String>{};
  for (final item in items) {
    byList.putIfAbsent(item.listId, () => []).add(item);
    names[item.listId] = item.listName;
  }
  int rank(String id) {
    final i = listOrder.indexOf(id);
    return i < 0 ? listOrder.length : i;
  }

  final ids = byList.keys.toList()
    ..sort((a, b) {
      final c = rank(a).compareTo(rank(b));
      return c != 0
          ? c
          : names[a]!.toLowerCase().compareTo(names[b]!.toLowerCase());
    });
  return [
    for (final id in ids)
      GroupSection(SectionHeader.list(id: id, name: names[id]!), byList[id]!),
  ];
}

/// 머리글 글자에 쓰는, 화면 쪽(`screen_strings.dart`)에 있는 캡처 근거 문구.
class HeaderTexts {
  const HeaderTexts({
    required this.weekdayName,
    required this.today,
    required this.tomorrow,
    required this.priorityName,
  });

  /// `DateTime.weekday`(월 1 … 일 7) → 「월」…「일」.
  final String Function(int weekday) weekdayName;

  /// 「{요일}, 오늘」·「{요일}, 내일」 ([확인: 원본 화면]).
  final String Function(String weekday) today;
  final String Function(String weekday) tomorrow;

  /// 우선순위 단계(5·3·1·0) → 「높음」·「중간」·「낮음」·「없음」 ([확인: 원본 화면]).
  final String Function(int step) priorityName;
}

/// 머리글의 글자. 날짜 머리글은 [today] 가 오늘이면 「{요일}, 오늘」, 내일이면 「{요일}, 내일」, 그 밖은 `{요일}, {M}월 {d}일`.
/// 작성 날짜는 `{M}월 {d}일`.
String sectionHeaderText(
  SectionHeader header,
  HeaderTexts texts, {
  required DateTime today,
}) {
  final base = startOfDay(today);
  switch (header.kind) {
    case SectionKind.overdue:
      return groupHeaderOverdueText;
    case SectionKind.noDate:
      return groupHeaderNoDateText;
    case SectionKind.noTag:
      return groupHeaderNoTagText;
    case SectionKind.tag:
    case SectionKind.list:
      return header.name!;
    case SectionKind.priority:
      return texts.priorityName(header.priority!);
    case SectionKind.createdDay:
      return _fill(groupHeaderCreatedPattern, header.day!, '');
    case SectionKind.day:
      final d = header.day!;
      final weekday = texts.weekdayName(d.weekday);
      if (d == base) {
        return texts.today(weekday);
      }
      if (d == addDays(base, 1)) {
        return texts.tomorrow(weekday);
      }
      return _fill(groupHeaderDatePattern, d, weekday);
  }
}

String _fill(String pattern, DateTime d, String weekday) => pattern
    .replaceAll('{요일}', weekday)
    .replaceAll('{M}', '${d.month}')
    .replaceAll('{d}', '${d.day}');
