/// 이동 창의 줄 순서 — spec.md §5.11.11, `18-move-list` / 6A 계약 A96(N29). 순수 Dart.
library;

import 'menu_model.dart';

sealed class MoveNode {
  const MoveNode();
}

final class MoveListNode extends MoveNode {
  const MoveListNode(this.list);

  final MenuListRow list;
}

final class MoveFolderNode extends MoveNode {
  const MoveFolderNode(this.group, this.lists);

  final MenuGroupRow group;
  final List<MenuListRow> lists;
}

int _byOrder(
  double sortA,
  String createdA,
  String idA,
  double sortB,
  String createdB,
  String idB,
) {
  final bySort = sortA.compareTo(sortB);
  if (bySort != 0) {
    return bySort;
  }
  final byCreated = createdA.compareTo(createdB);
  return byCreated != 0 ? byCreated : idA.compareTo(idB);
}

/// `18` [확인: 원본 화면]: 기본함이 맨 위이고, 그 아래는 메뉴와 같은 순서로 목록과 폴더가 섞인다. 보관한 목록은 없다.
/// [matches] 로 걸러진 뒤 빈 폴더는 뺀다.
List<MoveNode> moveNodes({
  required Iterable<MenuListRow> lists,
  required Iterable<MenuGroupRow> groups,
  bool Function(MenuListRow list)? matches,
}) {
  final open =
      [
        for (final l in lists)
          if (!l.isClosed && (matches?.call(l) ?? true)) l,
      ]..sort(
        (a, b) => _byOrder(
          a.sortOrder,
          a.createdAt,
          a.id,
          b.sortOrder,
          b.createdAt,
          b.id,
        ),
      );
  final groupIds = {for (final g in groups) g.id};
  final nodes = <({double sort, String created, String id, MoveNode node})>[
    for (final l in open)
      if (!l.isInbox && !groupIds.contains(l.groupId))
        (
          sort: l.sortOrder,
          created: l.createdAt,
          id: l.id,
          node: MoveListNode(l),
        ),
  ];
  for (final g in groups) {
    final inside = [
      for (final l in open)
        if (!l.isInbox && l.groupId == g.id) l,
    ];
    if (inside.isNotEmpty) {
      nodes.add((
        sort: g.sortOrder,
        created: g.createdAt,
        id: g.id,
        node: MoveFolderNode(g, inside),
      ));
    }
  }
  nodes.sort(
    (a, b) => _byOrder(a.sort, a.created, a.id, b.sort, b.created, b.id),
  );
  return [
    for (final l in open)
      if (l.isInbox) MoveListNode(l),
    for (final n in nodes) n.node,
  ];
}
