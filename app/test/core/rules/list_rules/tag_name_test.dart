import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/tag_name.dart';

void main() {
  group('§4.4 태그 이름: 앞뒤 공백 제거, 대소문자만 다른 이름은 같은 태그 (00 §2.2)', () {
    test('§4.4 「 Work 」 → 「Work」', () {
      expect(normalizeTagName(' Work '), 'Work');
      expect(normalizeTagName('\tWork\n'), 'Work');
    });

    test('§4.4 공백뿐이거나 빈 이름은 만들 수 없다', () {
      expect(normalizeTagName(''), isNull);
      expect(normalizeTagName('   '), isNull);
      expect(checkTagName('  ', const []), TagNameCheck.empty);
    });

    test('§4.4 「work」 는 이미 있는 「Work」 와 같은 태그라 막힌다 (A32)', () {
      expect(checkTagName('work', ['Work']), TagNameCheck.duplicate);
      expect(checkTagName(' WORK ', ['Work', 'home']), TagNameCheck.duplicate);
      expect(checkTagName('Work', ['Work']), TagNameCheck.duplicate);
    });

    test('§4.4 다른 이름은 만들 수 있다 (한글·내부 공백은 그대로)', () {
      expect(checkTagName('home', ['Work']), TagNameCheck.ok);
      expect(checkTagName('가 나', ['가']), TagNameCheck.ok);
    });

    test('Q88 이름 바꾸기에서 자기 자신의 대소문자만 바꾸는 것은 중복이 아니다 (서버 R12: x.id <> tg.id)', () {
      expect(checkTagName('work', ['Work', 'home'], selfName: 'Work'), TagNameCheck.ok);
      expect(checkTagName('home', ['Work', 'home'], selfName: 'Work'), TagNameCheck.duplicate);
    });

    test('§4.4 비교 열쇠는 소문자로 바꾼 값', () {
      expect(tagKey(' Work '), 'work');
    });
  });

  group('§4.4 R12 이름 바꾸기·지우기의 로컬 효과(할 일 태그 배열)', () {
    test('R12 이름 바꾸기: 대소문자 무시로 찾아 새 이름으로 바꾸고 다른 태그는 둔다', () {
      expect(renameTagInList(['home', 'Work'], 'work', 'Job'), ['home', 'Job']);
      expect(renameTagInList(['home'], 'Work', 'Job'), ['home']);
    });

    test('R12 바꾼 이름이 이미 배열에 있으면 하나만 남긴다', () {
      expect(renameTagInList(['Work', 'job'], 'Work', 'Job'), ['Job']);
    });

    test('R12 지우기: 그 태그만 뺀다 (대소문자 무시)', () {
      expect(removeTagFromList(['home', 'Work'], 'work'), ['home']);
      expect(removeTagFromList(['home'], 'work'), ['home']);
    });
  });
}
