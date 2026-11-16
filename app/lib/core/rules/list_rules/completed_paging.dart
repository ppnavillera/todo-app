/// 완료 항목 따로 불러오기 — spec.md §5.11.10 [확인].
library;

/// 완료 항목을 한도 + 1개 읽은 결과의 처리. 한도가 0보다 클 때만 따로 조회한다. 한도 + 1개를 읽어 한도를 넘으면 「더 불러오기」 칸을
/// 넣고 마지막 1개를 버린다. 다 읽었으면 「다 읽음」으로 표시한다.
class CompletedPage<T> {
  const CompletedPage({
    required this.items,
    required this.hasMore,
    required this.done,
    required this.queried,
  });

  final List<T> items;

  /// 「더 불러오기」 칸을 넣는가.
  final bool hasMore;

  /// 「다 읽음」으로 표시하는가.
  final bool done;

  /// 조회를 했는가 (한도가 0 이하면 읽지 않는다).
  final bool queried;
}

/// 조회에 쓸 개수: 한도가 0보다 클 때만 한도 + 1, 아니면 읽지 않는다 (null).
int? completedQueryCount(int limit) => limit > 0 ? limit + 1 : null;

CompletedPage<T> completedPage<T>(List<T> read, int limit) {
  if (limit <= 0) {
    return const CompletedPage(
      items: [],
      hasMore: false,
      done: false,
      queried: false,
    );
  }
  if (read.length > limit) {
    return CompletedPage(
      items: read.sublist(0, limit),
      hasMore: true,
      done: false,
      queried: true,
    );
  }
  return CompletedPage(
    items: List.of(read),
    hasMore: false,
    done: true,
    queried: true,
  );
}
