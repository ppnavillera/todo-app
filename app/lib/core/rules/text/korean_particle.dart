/// 이름 뒤에 붙는 조사 「로/으로」 (§5.11.8 4 복원 안내). 순수 Dart.
///
/// 사람 결정: 받침에 맞춘다 (「회사로」·「서울로」·「기본함으로」). 한글이 아닌 끝을 읽는 법은 새로 정함.
library;

const String _ro = '로';
const String _euro = '으로';

/// 읽는 법을 알 수 없는 이름에 붙인다. 어느 쪽으로 읽어도 틀리지 않는다.
const String _either = '(으)로';

/// [word] 뒤에 붙일 「로」·「으로」·「(으)로」.
///
/// 1. 끝의 괄호 묶음은 덧붙인 말이라 앞말을 따른다. 앞말에 읽을 것이 없으면 괄호 안을 읽는다.
/// 2. 끝의 공백·기호·이모지·낱자모(ㅋㅋ)는 건너뛰고 마지막으로 읽히는 글자를 본다.
/// 3. 한글은 받침이 없거나 ㄹ 이면 「로」, 그 밖은 「으로」.
/// 4. 숫자는 한자어로 읽는다(0 영·3 삼·6 육만 「으로」). `%`·`℃`·`℉`·`°` 는 「퍼센트」·「도」라 「로」.
/// 5. 영어 약자(대문자 셋 이하)와 한 글자는 글자 이름(M 엠·N 엔만 「으로」).
///    낱말은 m·n·ng·me·ne 로 끝나면 「으로」, 그 밖은 「로」.
/// 6. 그 밖의 문자이거나 읽을 것이 하나도 없으면 「(으)로」.
String directionParticle(String word) {
  final runes = word.runes.toList();
  return _particleAt(runes, _endBeforeBrackets(runes)) ??
      _particleAt(runes, runes.length) ??
      _either;
}

const Map<int, int> _openerOf = {
  0x29: 0x28, // )
  0x5D: 0x5B, // ]
  0x7D: 0x7B, // }
  0xFF09: 0xFF08, // ）
  0xFF3D: 0xFF3B, // ］
};

/// 읽는 말이 있는 기호. % ％ ℃ ℉ °
const Set<int> _spokenSymbols = {0x25, 0xFF05, 0x2103, 0x2109, 0xB0};

final RegExp _letterOrNumber = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// 소리 내어 읽지 않는 것: 공백·기호·이모지와 낱자모.
bool _isSilent(int rune) {
  if (_spokenSymbols.contains(rune) || (rune >= 0x300 && rune <= 0x36F)) {
    return false;
  }
  if (rune >= 0x3130 && rune <= 0x318F) {
    return true;
  }
  return !_letterOrNumber.hasMatch(String.fromCharCode(rune));
}

/// 끝의 괄호 묶음을 뺀 길이. 짝이 없는 닫는 괄호는 기호로 본다.
int _endBeforeBrackets(List<int> runes) {
  var end = runes.length;
  while (true) {
    var i = end - 1;
    while (i >= 0 && !_openerOf.containsKey(runes[i]) && _isSilent(runes[i])) {
      i--;
    }
    if (i < 0 || !_openerOf.containsKey(runes[i])) {
      return end;
    }
    final close = runes[i];
    final open = _openerOf[close]!;
    var depth = 0;
    for (; i >= 0; i--) {
      if (runes[i] == close) {
        depth++;
      } else if (runes[i] == open && --depth == 0) {
        break;
      }
    }
    if (i < 0) {
      return end;
    }
    end = i;
  }
}

/// `runes[0..end)` 에서 마지막으로 읽히는 글자의 조사. 읽을 것이 없으면 null.
String? _particleAt(List<int> runes, int end) {
  var i = end - 1;
  while (i >= 0 && _isSilent(runes[i])) {
    i--;
  }
  if (i < 0) {
    return null;
  }
  final rune = runes[i];
  // 완성형 한글: 받침 번호 0 = 없음, 8 = ㄹ.
  if (rune >= 0xAC00 && rune <= 0xD7A3) {
    final jong = (rune - 0xAC00) % 28;
    return jong == 0 || jong == 8 ? _ro : _euro;
  }
  // 조합형 자모: 가운뎃소리로 끝나거나 끝소리 ㄹ(U+11AF).
  if (rune >= 0x1160 && rune <= 0x11A7) {
    return _ro;
  }
  if (rune >= 0x11A8 && rune <= 0x11FF) {
    return rune == 0x11AF ? _ro : _euro;
  }
  if (_spokenSymbols.contains(rune)) {
    return _ro;
  }
  final digit = rune >= 0xFF10 && rune <= 0xFF19 ? rune - 0xFF10 : rune - 0x30;
  if (digit >= 0 && digit <= 9) {
    return const {0, 3, 6}.contains(digit) ? _euro : _ro;
  }
  if (_isLatin(rune)) {
    return _latinParticle(runes, i);
  }
  return _either;
}

bool _isLatin(int rune) =>
    (rune >= 0x41 && rune <= 0x5A) || (rune >= 0x61 && rune <= 0x7A);

String _latinParticle(List<int> runes, int last) {
  var start = last;
  while (start > 0 && _isLatin(runes[start - 1])) {
    start--;
  }
  final word = String.fromCharCodes(runes, start, last + 1);
  final lower = word.toLowerCase();
  final spelled =
      word.length == 1 || (word.length <= 3 && word == word.toUpperCase());
  final nasal = spelled
      ? lower.endsWith('m') || lower.endsWith('n')
      : const ['m', 'n', 'ng', 'me', 'ne'].any(lower.endsWith);
  return nasal ? _euro : _ro;
}
