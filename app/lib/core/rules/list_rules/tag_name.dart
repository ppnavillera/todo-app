/// 태그 이름 규칙 — 앞뒤 공백을 지우고, 대소문자만 다른 이름은 같은 태그로 본다 (spec §4.4, 00 §2.2 「키 = (user_id, 이름을 소문자로 바꾼 값). 앞뒤 공백 제거」).
library;

/// 저장할 이름: 앞뒤 공백을 지운다. 비면 null (만들 수 없다).
String? normalizeTagName(String input) {
  final name = input.trim();
  return name.isEmpty ? null : name;
}

/// 대소문자를 가리지 않는 비교 열쇠 (서버 유일 키와 같다: 이름을 소문자로 바꾼 값).
String tagKey(String name) => name.trim().toLowerCase();

/// [name] 이 [existing] 태그 이름과 대소문자만 다르거나 같은가.
/// 이름 바꾸기에서는 바꾸는 태그 자신의 이름을 [selfName] 으로 넘긴다 (자기 이름의 대소문자만 바꾸는 것은 허용, 서버 R12 와 같다).
bool tagNameTaken(String name, Iterable<String> existing, {String? selfName}) {
  final key = tagKey(name);
  final self = selfName == null ? null : tagKey(selfName);
  for (final other in existing) {
    final k = tagKey(other);
    if (k == key && k != self) {
      return true;
    }
  }
  return false;
}

/// 태그 이름 바꾸기의 판정: 새 이름을 정리했을 때 [TagNameCheck] 의 값.
enum TagNameCheck { ok, empty, duplicate }

TagNameCheck checkTagName(String input, Iterable<String> existing, {String? selfName}) {
  final name = normalizeTagName(input);
  if (name == null) {
    return TagNameCheck.empty;
  }
  return tagNameTaken(name, existing, selfName: selfName) ? TagNameCheck.duplicate : TagNameCheck.ok;
}

/// 할 일의 태그 배열에서 [oldName] 을 [newName] 으로 바꾼다(대소문자 무시로 찾고, 다른 태그는 그대로, 같은 이름이 둘이 되면 하나만 남긴다).
/// 서버 R12 `rename_tag` 의 할 일 배열 갱신을 로컬에 먼저 같게 적용하는 데 쓴다.
List<String> renameTagInList(List<String> tags, String oldName, String newName) {
  final key = tagKey(oldName);
  final out = <String>[];
  for (final t in tags) {
    final replaced = tagKey(t) == key ? newName : t;
    if (!out.any((e) => tagKey(e) == tagKey(replaced))) {
      out.add(replaced);
    }
  }
  return out;
}

/// 할 일의 태그 배열에서 [name] 을 뺀다(대소문자 무시). R12 `delete_tag` 의 로컬 효과.
List<String> removeTagFromList(List<String> tags, String name) {
  final key = tagKey(name);
  return [
    for (final t in tags)
      if (tagKey(t) != key) t,
  ];
}
