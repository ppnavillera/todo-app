/// 본문 저장 전 정리 — spec.md §5.2 [확인]: 본문의 `\r\n`·`\r` 을 `\n` 으로 바꿔서 저장한다.
library;

/// [content] 의 줄바꿈을 `\n` 하나로 맞춘다 (`\r\n` 먼저, 남은 `\r` 다음). 그 밖의 글자는 그대로 둔다 (앞뒤 공백도 자르지 않는다).
String normalizeContent(String content) =>
    content.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
