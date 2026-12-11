/// 목록 아래 완료 칸에 보일 할 일 고르기 (spec §5.11.10, 00 §10 행 31, ITEM-217, 4A-2 계약 단계 4·A53·A54).
/// 순수 Dart. 화면은 [completedTasksOf] 로 줄을 받고 `completed_paging.dart` 의 한도 + 1 판정으로 「더 불러오기」를 정한다.
library;

import '../policies/policies.dart';
import 'list_kind.dart';
import 'menu_model.dart';

/// 이 보기에 완료 칸이 있는가. 내일·다음 7일은 앞날을 보는 목록이라 완료 칸을 두지 않는다 [추정].
/// 기본함·일반 목록·전체·오늘·태그·폴더 보기에 있다 (ITEM-217 「모든 목록이 같은 설정을 쓴다」).
bool hasCompletedSection(MenuTarget target) {
  final smart = target.smart;
  return smart == null || smart == SpecialList.all || smart == SpecialList.today;
}

/// [target] 의 완료 칸 줄들: 닫은 시각이 늦은 것부터. 지워진 것(휴지통)·보관한 목록의 것은 뺀다.
///
/// - 기본함·일반 목록: 그 목록의 완료 할 일. 폴더: 그 안의(보관하지 않은) 목록의 것. 태그: 그 태그가 붙은 것. 전체: 모든 (보관하지 않은) 목록의 것.
/// - 오늘: **오늘 닫은 것만**(어제 완료한 것 없음). 포기한 것도 포함 [todayCompletedSectionIncludesAbandoned] (00 §10 행 31).
/// - 노트는 완료할 수 없어 없다. 하위 할 일도 독립한 줄로 나온다 (부모를 완료하면 하위도 함께 완료되므로 A48 이 여기서 보인다).
List<MenuTaskRow> completedTasksOf(MenuTarget target, MenuInputs input) {
  if (!hasCompletedSection(target)) {
    return const [];
  }
  bool visibleList(String listId) => !(input.listById(listId)?.isClosed ?? true);
  final isToday = target.smart == SpecialList.today;
  final inbox = input.inboxList;
  final found = <MenuTaskRow>[];
  for (final t in input.tasks) {
    if (t.deletedAt != null || t.isNote) {
      continue;
    }
    final closed = t.status == 2 || (isToday && todayCompletedSectionIncludesAbandoned && t.status == -1);
    if (!closed) {
      continue;
    }
    final inside = switch (target) {
      MenuTarget(:final smart?) => visibleList(t.listId) && (smart == SpecialList.all || _closedToday(t, input.today)),
      MenuTarget.inbox => inbox != null && t.listId == inbox.id,
      _ when target.isList => t.listId == target.id,
      _ when target.isGroup => input.lists.any((l) => l.id == t.listId && l.groupId == target.id && !l.isClosed),
      _ when target.isTag => t.tags.contains(target.id) && visibleList(t.listId),
      _ => false,
    };
    if (inside) {
      found.add(t);
    }
  }
  found.sort((a, b) {
    final byTime = (b.completedAtWall ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true)).compareTo(
      a.completedAtWall ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
    return byTime != 0 ? byTime : a.id.compareTo(b.id);
  });
  return found;
}

/// 닫은 시각이 오늘(앱 시간대 오늘 0시 이상 다음날 0시 미만)인가.
bool _closedToday(MenuTaskRow t, DateTime today) {
  final at = t.completedAtWall;
  if (at == null) {
    return false;
  }
  return !at.isBefore(today) && at.isBefore(today.add(const Duration(days: 1)));
}
