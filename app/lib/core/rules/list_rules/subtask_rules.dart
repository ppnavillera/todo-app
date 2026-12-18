/// 하위 할 일 추가 판정 — spec.md §5.5 [확인]·[추정], F5, Q120, 4B-2 계약 단계 1·A25·A26·A28.
///
/// 조상 수 세기와 표(0 가능 · 3 가능 · 4 불가)는 `depth.dart`(`ancestorCount`·`canAddSubtask`)에 있다. 이 파일은 그 위의 화면 판정이다.
library;

import 'depth.dart';

/// 「하위 할일 추가」를 눌렀을 때 갈 곳.
enum SubtaskAddRoute {
  /// 조상이 4개라 추가할 수 없다: 줄은 보이지만 누르면 안내만 띄운다 (§5.5 [추정], Q120 (1)).
  blocked,

  /// 「빠른 추가 바」 설정이 켜져 있다: 빠른 추가 팝업을 결과 모드로 연다 (F5 5 [확인]).
  quickAdd,

  /// 꺼져 있다: 빈 하위 행을 만들어 새 상세 화면으로 바로 연다 (F5 5 [확인]).
  newDetail,
}

/// 하위 할 일 추가의 갈래. [ancestors] 는 지금 할 일의 조상 수 (`ancestorCount`), [barEnabled] 는 「빠른 추가 바」 설정 값.
SubtaskAddRoute subtaskAddRoute({
  required int ancestors,
  required bool barEnabled,
}) {
  if (ancestors >= maxAncestors) {
    return SubtaskAddRoute.blocked;
  }
  return barEnabled ? SubtaskAddRoute.quickAdd : SubtaskAddRoute.newDetail;
}

/// 하위 할 일 줄(⋮ 의 「하위 할일 추가」·칸의 「+ 하위 할일 추가」)을 보이는가: 노트에는 두지 않는다 (§5.5 [추정], Q120 (2)).
bool showsSubtaskRows({required String kind}) => kind != 'note';

/// [rootId] 를 뿌리로 하는 하위 트리의 높이 (뿌리만 있으면 1, 자식이 있으면 2 …). [childrenOf] 는 한 할 일의 자식 ID 들 (삭제 표시 제외는 호출하는 쪽이 한다).
/// 되돌이(순환)는 한 번만 센다.
int subtreeHeight(
  String rootId,
  Iterable<String> Function(String id) childrenOf,
) {
  final seen = <String>{rootId};
  int walk(String id) {
    var deepest = 0;
    for (final child in childrenOf(id)) {
      if (seen.add(child)) {
        final h = walk(child);
        if (h > deepest) {
          deepest = h;
        }
      }
    }
    return deepest + 1;
  }

  return walk(rootId);
}
