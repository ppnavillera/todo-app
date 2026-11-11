/// 편집·체크 가능 조건(§5.1, §5.11.4), 하위 깊이(§5.5), 한도 비교(§5.4),
/// 특수 목록 조건(§5.11.2), 정렬·그룹(§5.11.9), 메뉴 구분선(§5.11.12). B-flutter.md §2.
/// 2단계에서 구현한다.
///
/// 스프린트 1T 에서 앞당긴 것은 §5.11.2 공통 조건 「삭제 표시가 없고」 하나뿐이다.
/// 나머지(본인 것·보관 목록·스마트 목록 표시 설정·삭제 대기·오늘/내일/최근 7일 조건 등)는 2단계에 남는다.
library;

/// spec §5.11.2 공통 조건 「삭제 표시가 없고」 — 삭제 표시(`deletedAt`, 00 §2.3 `deleted_at`)가 없으면 목록에 남는다.
bool isNotDeleted(DateTime? deletedAt) => deletedAt == null;

/// spec §5.11.2 공통 조건 「삭제 표시가 없고」 — 삭제 표시가 켜진 항목을 뺀 나머지를 **원래 순서대로** 돌려준다.
///
/// 00 §8.2-4: 휴지통 이동 같은 상태 변화는 삭제 표시가 바뀐 행으로 들어오므로, 화면은 이 판정으로 거른다.
List<T> withoutDeleted<T>(Iterable<T> items, DateTime? Function(T item) deletedAt) => [
      for (final item in items)
        if (isNotDeleted(deletedAt(item))) item,
    ];
