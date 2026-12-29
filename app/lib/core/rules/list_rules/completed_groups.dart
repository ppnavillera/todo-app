/// 「완료」 목록의 날짜 묶음과 더 불러오기 — spec.md F13 2·§5.11.3·§5.11.10 / 6B 계약 A69·A72, `6-08`. 순수 Dart.
///
/// 머리글 값은 `group_sections.dart` 의 [SectionHeader] 라, 글자는 [sectionHeaderText] 가 만든다(「목, 오늘」 `6-08`).
library;

import '../policies/policies.dart';
import '../time/wall_clock.dart';
import 'completed_paging.dart';
import 'group_sections.dart';
import 'menu_model.dart';

/// 완료 날짜 하나의 묶음.
class CompletedSection {
  const CompletedSection({
    required this.header,
    required this.rows,
    required this.total,
  });

  final SectionHeader header;

  /// 지금 보이는 줄 (한도까지).
  final List<MenuTaskRow> rows;

  /// 그 날의 전체 개수 (머리글에 보인다. 한도에 잘려도 줄지 않는다).
  final int total;
}

class CompletedSections {
  const CompletedSections({required this.sections, required this.hasMore});

  final List<CompletedSection> sections;

  /// 「더 불러오기」가 필요한가.
  final bool hasMore;

  /// 지금 보이는 줄의 ID (「모두 선택」의 대상).
  List<String> get visibleIds => [
    for (final s in sections)
      for (final r in s.rows) r.id,
  ];
}

/// [sorted] (닫은 시각 내림차순, `closedListRows`)를 완료 날짜(앱 시간대 벽시계의 날)로 묶어 [limit] 줄까지 보인다.
/// 처음 한도는 [completedLoadMoreCount], 더 불러올 때마다 그만큼 늘린다. 완료 시각이 없는 줄은 「날짜 없음」으로 맨 뒤.
CompletedSections groupCompleted(
  List<MenuTaskRow> sorted, {
  int limit = completedLoadMoreCount,
}) {
  final totals = <SectionHeader, int>{};
  for (final row in sorted) {
    totals.update(_headerOf(row), (n) => n + 1, ifAbsent: () => 1);
  }
  final page = completedPage(sorted, limit);
  final shown = <SectionHeader, List<MenuTaskRow>>{};
  for (final row in page.items) {
    shown.putIfAbsent(_headerOf(row), () => []).add(row);
  }
  return CompletedSections(
    sections: [
      for (final e in shown.entries)
        CompletedSection(header: e.key, rows: e.value, total: totals[e.key]!),
    ],
    hasMore: page.hasMore,
  );
}

SectionHeader _headerOf(MenuTaskRow row) {
  final at = row.completedAtWall;
  return at == null
      ? const SectionHeader.noDate()
      : SectionHeader.day(startOfDay(at));
}
