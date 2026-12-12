/// 빈 할 일 정리 — spec.md §5.2 「빈 할 일 정리」 [확인], F3 6, 00 §5.2 R6 `p_empty_task_only`.
///
/// 상세 편집 모드에서 **제목·본문이 모두 비어 있고 바뀐 것이 없으면** 닫을 때 그 할 일을 완전히 지운다(휴지통을 거치지 않는다).
/// 「바뀐 것이 없다」의 기준은 저장 성공 때마다 갱신되는 원본 사본과 같은 것이다 (Q108 [추정], 수정안 D-60). 그래서 쳤다 지워서
/// 원본과 같아진 빈 할 일은 지우고, 원래 글이 있던 할 일의 글을 모두 지운 것은 바뀐 것이 있어 지우지 않는다.
/// 이 규칙을 상세를 닫을 때 부르는 연결은 4B-2 다 (ITEM-142).
library;

import 'detail_dirty.dart';

/// 닫을 때 영구 삭제할 빈 할 일인가. 공백만 있는 제목·본문은 「비었다」가 아니다 (spec 이 비었다고만 적었고 자르는 규칙이 없다).
bool shouldPurgeEmptyTask({
  required String title,
  required String content,
  required DetailOriginal original,
}) =>
    title.isEmpty &&
    content.isEmpty &&
    !detailChanged(title: title, content: content, original: original);
