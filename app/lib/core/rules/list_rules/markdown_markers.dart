/// 마크다운 첨부가 있는 본문인가 — spec.md §5.4 「마크다운 첨부 확인」 (판정 기준은 Q107 [추정], 표지 목록은 `policies.dart` 한 곳).
library;

import '../policies/policies.dart';

/// [content] 에 서식 표지가 하나라도 있으면 true. 줄 첫머리에서만 세는 표지(`# `·`> `)는 각 줄의 맨 앞만 본다.
/// 목록 표지 `- ` 는 표지가 아니다.
bool hasMarkdownMarkers(
  String content, {
  List<({String marker, bool atLineStart})> markers = markdownMarkersForConfirm,
}) {
  final lines = content.split(RegExp(r'\r\n|\r|\n'));
  for (final m in markers) {
    if (m.atLineStart) {
      if (lines.any((line) => line.startsWith(m.marker))) {
        return true;
      }
    } else if (content.contains(m.marker)) {
      return true;
    }
  }
  return false;
}
