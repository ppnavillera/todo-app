/// 삭제 묶음에 담을 행 고르기 — 6A 계약 D3, 00 §5.2 R4 「하위 할 일도 같이 보낸다」, 3C X9. 순수 Dart.
library;

import '../policies/policies.dart';

/// [rowIds] 는 지울 행(고른 것 + 자손), [detach] 는 지우지 않고 부모 연결만 비워 뿌리 줄로 남길 행.
class DeleteTree {
  const DeleteTree({required this.rowIds, required this.detach});

  final List<String> rowIds;
  final List<String> detach;
}

/// [selected] 와 그 자손을 모은다.
///
/// 서버에 없는 `kept` 자손([kept], 모든 깊이)은 지우지 않는다(3C X9 「저장된 적 없는 글을 말없이 지우지 않는다」):
/// 지워지는 것과 만나는 자리의 행을 [DeleteTree.detach] 에 담고 그 아래는 그 행에 붙은 채 남긴다. 직접 고른 `kept` 는 지운다.
///
/// 이미 휴지통인 행([trashed])은 담지 않는다(대기 중에 휴지통 화면에서 숨지 않게). 서버 R4 처럼 그 아래 살아 있는 것은
/// 거쳐 내려가 담는다. 휴지통인 행 바로 아래의 `kept` 는 그대로 둔다.
DeleteTree deleteTreeOf(
  Iterable<String> selected,
  Iterable<({String id, String? parentId})> rows, {
  Set<String> kept = const {},
  Set<String> trashed = const {},
}) {
  final children = <String, List<String>>{};
  for (final row in rows) {
    final parent = row.parentId;
    if (parent != null) {
      children.putIfAbsent(parent, () => []).add(row.id);
    }
  }
  // [queue] 는 거쳐 가는 것 모두. 지울 것은 그 가운데 휴지통이 아닌 것.
  final taken = <String>{...selected};
  final queue = [...taken];
  final detach = <String>[];
  for (var i = 0; i < queue.length; i++) {
    for (final child in children[queue[i]] ?? const <String>[]) {
      if (taken.contains(child)) {
        continue;
      }
      if (kept.contains(child)) {
        if (!trashed.contains(queue[i])) {
          detach.add(child);
        }
        continue;
      }
      taken.add(child);
      queue.add(child);
    }
  }
  return DeleteTree(
    rowIds: [
      for (final id in queue)
        if (!trashed.contains(id)) id,
    ],
    detach: detach,
  );
}

/// 50개 확인 창(`needsDeleteConfirm`)에 넣을 개수: 기본은 **고른 수**(자손 제외) [deleteConfirmCountsSelectedOnly].
int deleteConfirmCount(Iterable<String> selected, DeleteTree tree) =>
    deleteConfirmCountsSelectedOnly
    ? selected.toSet().length
    : tree.rowIds.length;
