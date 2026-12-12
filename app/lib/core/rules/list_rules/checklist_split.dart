/// 텍스트 ↔ 체크리스트 변환 — spec.md §5.4 (변환 규칙은 Q106 [추정], 수정안 D-59).
///
/// - 텍스트 → 체크리스트: 본문을 줄 단위로 나눠 앞뒤 공백을 지우고 비지 않은 줄마다 항목 하나를 만든 뒤 본문은 비운다.
/// - 체크리스트 → 텍스트: 항목 제목을 줄바꿈으로 이어 본문 뒤에 붙이고 항목은 삭제 표시한다 (정책 `checklistToTextAppendsItemsToBody`).
/// - 무료 한도: 항목 수 − 1 < 하위 항목 한도 (`limits.dart` 의 `checklistConversionAllowed`).
library;

import '../policies/policies.dart';

/// 본문 → 항목 제목들 (순서 그대로). 줄은 `\r\n`·`\r`·`\n` 으로 나누고 빈 줄·공백뿐인 줄은 건너뛴다.
List<String> splitContentToItems(String content) => [
  for (final line in content.split(RegExp(r'\r\n|\r|\n')))
    if (line.trim().isNotEmpty) line.trim(),
];

/// 체크리스트 → 텍스트 때의 새 본문. 항목 제목을 줄바꿈으로 이어 [content] 뒤에 붙인다 (본문이 비어 있지 않고 `\n` 으로 끝나지 않으면 줄바꿈을 하나 더한다).
/// 정책이 꺼져 있으면 본문을 그대로 둔다.
String joinItemsToContent(
  String content,
  List<String> itemTitles, {
  bool append = checklistToTextAppendsItemsToBody,
}) {
  if (!append || itemTitles.isEmpty) {
    return content;
  }
  final joined = itemTitles.join('\n');
  if (content.isEmpty) {
    return joined;
  }
  return content.endsWith('\n') ? '$content$joined' : '$content\n$joined';
}
