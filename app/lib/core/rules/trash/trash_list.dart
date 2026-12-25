/// 휴지통 화면의 줄 — spec.md §5.11.8 / 6B 계약 A52·A53·D13. 순수 Dart.
library;

import '../list_rules/menu_model.dart';
import '../policies/policies.dart';

/// §5.11.8 [확인] 「최소 50개씩 읽는다」.
const int trashPageSize = 50;

/// 휴지통에 있는 것(노트·보관 목록의 것 포함). 되돌리기 대기 중([hiddenIds])은 뺀다 (§5.11.8 [확인]).
/// 늦게 고친 것부터 ([trashSortedByModifiedAt]), 시각이 없는 것은 맨 뒤, 같으면 ID.
List<MenuTaskRow> trashRows(
  Iterable<MenuTaskRow> tasks, {
  Set<String> hiddenIds = const {},
}) {
  final rows = [
    for (final t in tasks)
      if (t.deletedAt != null && !hiddenIds.contains(t.id)) t,
  ];
  DateTime? timeOf(MenuTaskRow t) =>
      trashSortedByModifiedAt ? DateTime.tryParse(t.modifiedAt) : t.deletedAt;
  rows.sort((a, b) {
    final at = timeOf(a);
    final bt = timeOf(b);
    if (at == null || bt == null) {
      if (at != bt) {
        return at == null ? 1 : -1;
      }
    } else {
      final byTime = bt.compareTo(at);
      if (byTime != 0) {
        return byTime;
      }
    }
    return a.id.compareTo(b.id);
  });
  return rows;
}
