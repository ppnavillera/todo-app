/// 빠른 추가 초기값 — spec.md §5.7 「초기값(새 앱 [추정])」, F2 2, Q119 (1), 수정안 D-64, 4B-2 계약 단계 1·A17.
///
/// 호출한 보기마다 목록·날짜·태그를 다르게 채운다. 표는 `policies.dart` 의 [quickAddInitialByView] 이고, 00 §10 행 7 의 [quickAddFillsFromCaller] 가 참일 때만 쓴다.
/// 날짜는 벽시계 값(`DateTime.utc(...)`)이고 「오늘」은 호출하는 쪽이 정해 넘긴다 (시계를 직접 읽지 않는다).
library;

import '../list_rules/list_kind.dart';
import '../list_rules/menu_model.dart';
import '../policies/policies.dart';

/// 빠른 추가를 연 보기 종류.
enum QuickAddView {
  /// 일반 목록과 기본함 (「지금 보는 목록」).
  list,
  today,
  tomorrow,
  week,
  all,
  tag,
  group;

  /// `quickAddInitialByView` 의 키.
  String get key => name;
}

/// 지금 보여 주는 대상 [target] (숨김 설정인 특수 목록은 기본함으로 바뀐 `effectiveTarget` 결과)에서 연 빠른 추가의 보기 종류. 「+」가 없는 보기(완료·휴지통 등)면 null.
QuickAddView? quickAddViewFor(MenuTarget target) {
  if (target == MenuTarget.inbox || target.isList) {
    return QuickAddView.list;
  }
  if (target.isTag) {
    return QuickAddView.tag;
  }
  if (target.isGroup) {
    return QuickAddView.group;
  }
  return switch (target.smart) {
    SpecialList.today => QuickAddView.today,
    SpecialList.tomorrow => QuickAddView.tomorrow,
    SpecialList.week => QuickAddView.week,
    SpecialList.all => QuickAddView.all,
    _ => null,
  };
}

/// 호출한 보기가 채워 주는 초기값.
class QuickAddInitial {
  const QuickAddInitial({
    required this.listId,
    this.startDay,
    this.tags = const [],
  });

  /// 새 할 일의 목록 ID.
  final String listId;

  /// 시작 날짜(그 날 00:00 벽시계, 종일). 없으면 날짜 없음. 마감은 비운다 (F4 4 의 시작·마감·종일 규칙을 빌림).
  final DateTime? startDay;

  /// 미리 붙일 태그 이름들 (태그 보기에서 연 경우 그 태그).
  final List<String> tags;

  bool get isAllDay => startDay != null;

  @override
  bool operator ==(Object other) =>
      other is QuickAddInitial &&
      other.listId == listId &&
      other.startDay == startDay &&
      _sameList(other.tags, tags);

  @override
  int get hashCode => Object.hash(listId, startDay, Object.hashAll(tags));

  @override
  String toString() => 'QuickAddInitial($listId, $startDay, $tags)';

  static bool _sameList(List<String> a, List<String> b) {
    if (a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) {
        return false;
      }
    }
    return true;
  }
}

/// [view] 에서 연 빠른 추가의 초기값.
///
/// - [currentListId]: 지금 보는 일반 목록(기본함 포함)의 ID. 일반 목록이 아닌 보기에서는 쓰지 않는다.
/// - [inboxListId]: 기본함 ID.
/// - [tagName]: 태그 보기의 태그 이름.
/// - [today]: 오늘 0시(벽시계 UTC 값).
/// - [fillsFromCaller]·[table]: 정책 (테스트가 뒤집어 본다). 꺼져 있으면 기본함·날짜 없음·태그 없음.
QuickAddInitial quickAddInitialFor({
  required QuickAddView view,
  required String inboxListId,
  required DateTime today,
  String? currentListId,
  String? tagName,
  bool fillsFromCaller = quickAddFillsFromCaller,
  Map<String, Map<String, String>> table = quickAddInitialByView,
}) {
  if (!fillsFromCaller) {
    return QuickAddInitial(listId: inboxListId);
  }
  final row =
      table[view.key] ?? const {'list': 'inbox', 'date': 'none', 'tag': 'none'};
  final listId = row['list'] == 'current'
      ? (currentListId ?? inboxListId)
      : inboxListId;
  final day = DateTime.utc(today.year, today.month, today.day);
  final startDay = switch (row['date']) {
    'today' => day,
    'tomorrow' => day.add(const Duration(days: 1)),
    _ => null,
  };
  final tags =
      row['tag'] == 'current' && tagName != null && tagName.trim().isNotEmpty
      ? [tagName]
      : const <String>[];
  return QuickAddInitial(listId: listId, startDay: startDay, tags: tags);
}
