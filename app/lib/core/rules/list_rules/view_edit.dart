/// 목록 화면의 정렬·그룹 바꾸기와 끌어 순서 바꾸기 규칙 (spec §5.11.9·§4.10, 4A-2 계약 단계 3·K1·K3·K4).
/// 순수 Dart — 화면이 칩을 눌렀을 때 무엇을 어디에 저장할지, 끌어 놓은 뒤 어떤 값을 보낼지를 정한다.
library;

import 'custom_order.dart';
import 'list_view.dart';
import 'menu_model.dart';
import 'sort_choices.dart';
import 'sort_group.dart';

/// 이 보기의 정렬·그룹 선택지 종류: 기본함·일반 목록은 [SortViewKind.list], 오늘·전체·내일·다음 7일은 [SortViewKind.special],
/// 태그·폴더 보기는 [SortViewKind.tagOrFolder].
SortViewKind sortViewKindOf(MenuTarget target) {
  if (target == MenuTarget.inbox || target.isList) {
    return SortViewKind.list;
  }
  if (target.isTag || target.isGroup) {
    return SortViewKind.tagOrFolder;
  }
  return SortViewKind.special;
}

/// 정렬 칩 [tapped] 를 누른 뒤의 설정 (K3): 이미 고른 칩이면 방향이 있는 칩만 뒤집고, 다른 칩이면 그 칩의 기본 방향. 그룹은 그대로.
ListViewSettings settingsAfterSortChip(
  ListViewSettings current,
  SortKey tapped,
) {
  final next = selectSortChip(
    SortSelection(current.sort, descending: current.descending),
    tapped,
  );
  return ListViewSettings(
    group: current.group,
    chipGroup: current.chipGroup,
    sort: next.key,
    descending: next.descending,
  );
}

/// 그룹 칩 [tapped] 를 누른 뒤의 설정. 그룹 칩에는 방향이 없고 정렬은 그대로다. 「사용자 설정」은 그리기만 「없음」과 같다 (K2 (b)).
ListViewSettings settingsAfterGroupChip(
  ListViewSettings current,
  SortKey tapped,
) {
  final drawn = tapped == SortKey.customOrder ? SortKey.none : tapped;
  return ListViewSettings(
    group: drawn,
    chipGroup: tapped,
    sort: current.sort,
    descending: current.descending,
  );
}

/// 정렬·그룹 설정을 저장할 곳과 저장 문자열 (N4). 일반 목록은 `lists.group_by`·`sort_by`·`sort_dir`, 그 밖의 보기는
/// `user_settings.data.listView.views.{[viewKey]}` 의 `groupBy`·`sortBy`·`sortDir` 이다 (K1).
class ViewSettingsWrite {
  const ViewSettingsWrite.list({
    required String this.listId,
    required this.groupBy,
    required this.sortBy,
    required this.sortDir,
  }) : viewKey = null;
  const ViewSettingsWrite.view({
    required String this.viewKey,
    required this.groupBy,
    required this.sortBy,
    required this.sortDir,
  }) : listId = null;

  /// 일반 목록이면 그 목록 ID, 아니면 null.
  final String? listId;

  /// 그 밖의 보기이면 `smart:today`·`tag:{태그 ID}`·`group:{폴더 ID}`, 아니면 null.
  final String? viewKey;
  final String groupBy;
  final String sortBy;
  final String sortDir;

  @override
  String toString() =>
      'ViewSettingsWrite(${listId ?? viewKey}, $groupBy, $sortBy, $sortDir)';
}

/// [next] 를 [target] 의 어디에 저장할지. 저장할 곳을 못 찾으면(행이 없는 목록·못 찾는 태그) null.
ViewSettingsWrite? viewSettingsWriteOf(
  MenuTarget target,
  MenuInputs input,
  ListViewSettings next,
) {
  final groupBy = storedValueOf(next.chipGroup);
  final sortBy = storedValueOf(next.sort);
  final sortDir = storedDirectionOf(descending: next.descending);
  if (specialViewKindOf(target) == null) {
    final list = target == MenuTarget.inbox
        ? input.inboxList
        : input.listById(target.id ?? '');
    return list == null
        ? null
        : ViewSettingsWrite.list(
            listId: list.id,
            groupBy: groupBy,
            sortBy: sortBy,
            sortDir: sortDir,
          );
  }
  final key = settingsKeyOf(target, input);
  return key == null
      ? null
      : ViewSettingsWrite.view(
          viewKey: key,
          groupBy: groupBy,
          sortBy: sortBy,
          sortDir: sortDir,
        );
}

// ── 끌어 순서 바꾸기 (ITEM-137, K4) ───────────────────────────────────

/// 같은 단계의 줄 하나와 그 아래 들여 쓴 줄들 (끌면 아래 줄도 같이 움직인다).
class ViewBlock {
  const ViewBlock(this.row, this.children);

  final ViewRow row;
  final List<ViewBlock> children;
}

/// 구간의 평평한 줄들을 같은 단계끼리 묶는다. 줄의 `depth` 가 커지면 앞 줄의 아래 줄이다.
/// 체크리스트 항목 줄은 끌 수 없는 줄이라 이 보기(오늘 목록)에서는 쓰지 않는다 — 있으면 그대로 아래 줄로 둔다.
List<ViewBlock> viewBlocksOf(List<ViewRow> rows) {
  // rows[from..to) 안에서 [depth] 단계의 줄마다 그 아래 줄들을 한 덩이로 묶는다.
  List<ViewBlock> build(int from, int to, int depth) {
    final out = <ViewBlock>[];
    var i = from;
    while (i < to) {
      var j = i + 1;
      while (j < to && rows[j].depth > rows[i].depth) {
        j++;
      }
      out.add(ViewBlock(rows[i], build(i + 1, j, rows[i].depth + 1)));
      i = j;
    }
    return out;
  }

  return build(0, rows.length, 0);
}

/// 끌어 놓은 뒤 저장할 `sort_orders` 값 (`list:{listId}`, 한 요청 — 계약 2장 단계 3: 그 목록의 **보이는 줄 전부**의 새 위치 값).
///
/// [siblingIdsInNewOrder] 는 놓은 뒤의 같은 단계 줄들의 할 일 ID, [movedId] 는 끌린 줄, [visibleIds] 는 그 목록에 보이는 할 일 줄 전부
/// (하위 할 일 포함)다. 같은 단계 줄의 새 값은 `orderAfterDrop` 이 정하고(이웃 사이 값 하나 또는 다시 매김), 나머지 보이는 줄은 지금 값
/// 그대로 담는다. 현재 값은 `sort_orders` 가 이기고 없으면 `tasks.sort_order` 다 (§4.10 값 합치기).
Map<String, double> sortOrdersAfterDrop({
  required MenuInputs input,
  required List<String> siblingIdsInNewOrder,
  required String movedId,
  required Iterable<String> visibleIds,
}) {
  final byId = {for (final t in input.tasks) t.id: t};
  final current = <String, double>{
    for (final id in siblingIdsInNewOrder)
      if (byId[id] != null) id: taskOrderOf(byId[id]!, input),
  };
  final dropped = orderAfterDrop(
    idsInNewOrder: siblingIdsInNewOrder,
    current: current,
    movedId: movedId,
  );
  if (dropped.isEmpty) {
    return const {};
  }
  return {
    for (final id in visibleIds)
      if (dropped[id] != null)
        id: dropped[id]!
      else if (byId[id] != null)
        id: taskOrderOf(byId[id]!, input),
    ...dropped,
  };
}

/// 이 보기에서 줄을 끌 수 있는가 (A41): 기본함·일반 목록이고, 정렬이 사용자 설정이고, 그룹이 없음·사용자 설정일 때만.
bool dragAllowedIn(MenuTarget target, ListViewSettings settings) =>
    dragReorderAllowed(
      isListView: sortViewKindOf(target) == SortViewKind.list,
      sort: settings.sort,
      group: settings.chipGroup,
    );

/// 끌어 놓은 값을 저장할 `sort_orders.view_key` 를 만들 목록 ID: 기본함이면 기본함 행의 ID, 일반 목록이면 그 ID. 못 찾으면 null.
String? dragListIdOf(MenuTarget target, MenuInputs input) {
  if (sortViewKindOf(target) != SortViewKind.list) {
    return null;
  }
  return target == MenuTarget.inbox ? input.inboxList?.id : target.id;
}
