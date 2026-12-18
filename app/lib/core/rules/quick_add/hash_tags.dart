/// 제목 속 `#이름` 을 태그로 — spec.md §5.7 「제목 속 `#이름` 낱말…」 [추정], Q119 (3), 사람 결정 H-h, 수정안 D-16↔D-41, 4B-2 계약 A18 (기대값 표 14줄).
///
/// 규칙: `#` 이 글 처음이거나 공백 바로 뒤일 때만 **낱말**(공백이 아닌 글자들의 한 묶음) 전체가 `#이름` 인지 본다. 이름이 **기존 태그와 같으면**(대소문자 무시, 저장 이름은 기존 표기)
/// 그 낱말을 제목에서 떼고 태그로 붙인다. 떼어 낸 자리의 앞뒤 공백은 하나로 줄이고 제목의 앞뒤 공백은 자른다. **떼고 나서 제목이 비면 떼지 않고 글자 그대로 두며 태그도 붙이지 않는다.**
/// 같은 태그가 둘이면 한 번만. 호출 화면의 태그([baseTags])와 글 속 태그는 중복 없이 합친다. 기존 태그가 아니면 새 태그를 만들지 않는다.
library;

import '../list_rules/tag_name.dart';
import '../policies/policies.dart';

/// 저장할 제목과 태그.
class HashTagResult {
  const HashTagResult({required this.title, required this.tags});

  final String title;
  final List<String> tags;

  @override
  bool operator ==(Object other) =>
      other is HashTagResult && other.title == title && _same(other.tags, tags);

  @override
  int get hashCode => Object.hash(title, Object.hashAll(tags));

  @override
  String toString() => 'HashTagResult($title, $tags)';

  static bool _same(List<String> a, List<String> b) {
    if (a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) {
        return false;
      }
    }
    return true;
  }
}

/// [input] 의 제목에서 기존 태그([existingTags])와 같은 `#이름` 낱말을 떼어 태그로 옮긴다. [baseTags] 는 호출 화면이 이미 정한 태그(앞에 둔다).
/// [matchExistingOnly] (정책 `quickAddHashTagsMatchExistingOnly`)가 꺼져 있으면 아무것도 떼지 않는다 (이번 스프린트에는 켜진 쪽만 있다).
HashTagResult extractHashTags(
  String input, {
  required Iterable<String> existingTags,
  Iterable<String> baseTags = const [],
  bool matchExistingOnly = quickAddHashTagsMatchExistingOnly,
}) {
  final base = _dedupe(baseTags);
  if (!matchExistingOnly) {
    return HashTagResult(title: input, tags: base);
  }
  final existingByKey = <String, String>{};
  for (final name in existingTags) {
    existingByKey.putIfAbsent(tagKey(name), () => name);
  }

  // 공백과 낱말로 쪼갠다 (공백 한 묶음도 한 조각).
  final pieces = RegExp(
    r'\s+|\S+',
  ).allMatches(input).map((m) => m.group(0)!).toList();
  final isSpace = [for (final p in pieces) p.trim().isEmpty];
  final found = <String>[];
  final removed = List<bool>.filled(pieces.length, false);
  for (var i = 0; i < pieces.length; i++) {
    final piece = pieces[i];
    if (isSpace[i] || !piece.startsWith('#') || piece.length == 1) {
      continue;
    }
    final existing = existingByKey[tagKey(piece.substring(1))];
    if (existing != null) {
      removed[i] = true;
      found.add(existing);
    }
  }
  if (found.isEmpty) {
    return HashTagResult(title: input, tags: base);
  }

  // 떼어 낸 자리 둘레의 공백은 하나로 줄인다. 처음 글에서는 공백 조각이 둘 붙는 일이 없으므로(한 묶음이 한 조각), 붙은 공백 조각은 낱말을 떼어서 생긴 것이다.
  final out = StringBuffer();
  var lastWasSpace = false;
  for (var i = 0; i < pieces.length; i++) {
    if (removed[i]) {
      continue;
    }
    if (isSpace[i]) {
      out.write(
        lastWasSpace ? '' : (_followsRemoval(removed, i) ? ' ' : pieces[i]),
      );
      lastWasSpace = true;
    } else {
      out.write(pieces[i]);
      lastWasSpace = false;
    }
  }
  final title = out.toString().trim();
  if (title.isEmpty) {
    return HashTagResult(title: input, tags: base);
  }
  return HashTagResult(title: title, tags: _dedupe([...base, ...found]));
}

/// 공백 조각 [i] 의 앞이나 뒤 낱말이 떼어졌는가 (그러면 그 둘레 공백을 하나로 줄인다).
bool _followsRemoval(List<bool> removed, int i) =>
    (i > 0 && removed[i - 1]) || (i + 1 < removed.length && removed[i + 1]);

List<String> _dedupe(Iterable<String> names) {
  final seen = <String>{};
  return [
    for (final name in names)
      if (seen.add(tagKey(name))) name,
  ];
}
