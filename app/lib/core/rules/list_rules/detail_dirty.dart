/// 상세에서 제목·본문이 바뀌었는가 — spec.md §5.2 [확인] 「제목이나 본문이 실제로 바뀌었을 때만 예약한다」, 「원본 사본」 (Q108 [추정]).
///
/// 「원본」은 저장에 성공할 때마다 방금 값으로 바뀌는 사본이다. 커서 이동·같은 값 입력은 글자가 같아 「안 바뀜」이고,
/// 쳤다 지워서 원본과 같아지면 그것도 「안 바뀜」이다. 본문은 저장 때 `\r\n`·`\r` 이 `\n` 으로 바뀌므로 같은 규칙으로 맞춘 값끼리 비교한다.
library;

import 'content_normalize.dart';

/// 원본 사본: 마지막으로 저장에 성공한(또는 처음 연) 제목·본문.
class DetailOriginal {
  const DetailOriginal({required this.title, required this.content});

  final String title;
  final String content;
}

/// 지금 입력한 [title]·[content] 가 [original] 과 다른가 (제목은 그대로, 본문은 줄바꿈을 맞춘 값으로 비교).
bool detailChanged({
  required String title,
  required String content,
  required DetailOriginal original,
}) =>
    title != original.title ||
    normalizeContent(content) != normalizeContent(original.content);
