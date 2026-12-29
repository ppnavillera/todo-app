/// 휴지통 복원의 범위·보관 목록 막기·안내 종류 — spec.md §5.11.8 / 6B 계약 D5~D7·결B13. 순수 Dart.
///
/// 안내 문구 자체는 화면이 갖는다. 서버 결과가 다르면 당겨온 값을 따른다(연결의 일).
library;

import '../list_rules/menu_model.dart';

class RestorePlan {
  const RestorePlan({
    required this.restoreIds,
    required this.destinationListIds,
    required this.blockedIds,
    required this.blockedIsNote,
  });

  /// 복원되는 할 일 (고른 것과 휴지통에 있는 그 자손).
  final Set<String> restoreIds;

  /// 복원되는 모두가 돌아가는 목록. 원래 목록이 없으면 받은편지함 (D7).
  final Set<String> destinationListIds;

  /// 보관 목록 때문에 휴지통에 남는 할 일 (그 트리 전체, 결B13).
  final Set<String> blockedIds;

  /// 막힌 트리의 뿌리가 모두 노트인가 (안내 낱말 「메모」).
  final bool blockedIsNote;

  bool get hasBlocked => blockedIds.isNotEmpty;

  /// 목록이 **하나**면 그 ID (「{목록}으로 …」), 둘 이상이거나 없으면 null (「원래 목록으로 …」).
  String? get singleListId =>
      destinationListIds.length == 1 ? destinationListIds.single : null;
}

/// [chosen] 을 복원할 때의 계획. [tasks] 는 할 일 전체(휴지통이 아닌 것도 부모·자식 연결에 쓴다), [lists] 는 목록 전체.
///
/// - 서버 R5 처럼 **휴지통에 있는 자손도 함께** 복원한다 (D5). 하위만 고르면 그 아래만 (연결은 유지).
///   살아 있는 자손도 거쳐 내려가되, 복원·보관 판정·목록 수는 휴지통인 것만 센다.
/// - 한 트리에 원래 목록이 보관 목록인 것이 하나라도 있으면 그 트리를 통째로 뺀다 (D6).
RestorePlan planRestore({
  required Set<String> chosen,
  required Iterable<MenuTaskRow> tasks,
  required Iterable<MenuListRow> lists,
}) {
  final byId = {for (final t in tasks) t.id: t};
  final trashed = {
    for (final t in byId.values)
      if (t.deletedAt != null) t.id: t,
  };
  final children = <String, List<MenuTaskRow>>{};
  for (final t in byId.values) {
    final parent = t.parentId;
    if (parent != null) {
      children.putIfAbsent(parent, () => []).add(t);
    }
  }
  final listById = {for (final l in lists) l.id: l};
  String? inboxId;
  for (final l in listById.values) {
    if (l.isInbox) {
      inboxId = l.id;
      break;
    }
  }

  bool underChosen(MenuTaskRow t) {
    final seen = <String>{t.id};
    var parent = t.parentId;
    while (parent != null && byId.containsKey(parent) && seen.add(parent)) {
      if (chosen.contains(parent) && trashed.containsKey(parent)) {
        return true;
      }
      parent = byId[parent]!.parentId;
    }
    return false;
  }

  final restore = <String>{};
  final destinations = <String>{};
  final blocked = <String>{};
  var blockedAllNotes = true;
  for (final id in chosen) {
    final root = trashed[id];
    if (root == null || underChosen(root)) {
      continue;
    }
    // [seen] 은 거쳐 간 것 모두, [tree] 는 그 가운데 휴지통인 것.
    final seen = <String>{id};
    final tree = <String, MenuTaskRow>{id: root};
    final queue = [root];
    while (queue.isNotEmpty) {
      final current = queue.removeLast();
      for (final child in children[current.id] ?? const <MenuTaskRow>[]) {
        if (seen.add(child.id)) {
          if (child.deletedAt != null) {
            tree[child.id] = child;
          }
          queue.add(child);
        }
      }
    }
    if (tree.values.any((t) => listById[t.listId]?.isClosed ?? false)) {
      blocked.addAll(tree.keys);
      blockedAllNotes = blockedAllNotes && root.isNote;
      continue;
    }
    restore.addAll(tree.keys);
    for (final t in tree.values) {
      destinations.add(
        listById.containsKey(t.listId) ? t.listId : inboxId ?? t.listId,
      );
    }
  }
  return RestorePlan(
    restoreIds: restore,
    destinationListIds: destinations,
    blockedIds: blocked,
    blockedIsNote: blocked.isNotEmpty && blockedAllNotes,
  );
}
