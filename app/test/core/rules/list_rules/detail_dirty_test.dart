import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';

void main() {
  const original = DetailOriginal(title: '제목', content: 'a\nb');

  group('§5.2 [확인] 제목이나 본문이 실제로 바뀌었을 때만 (원본 사본과 비교, Q108)', () {
    test('§5.2 같은 값(커서 이동·같은 값 입력)은 바뀌지 않았다', () {
      expect(
        detailChanged(title: '제목', content: 'a\nb', original: original),
        isFalse,
      );
    });
    test('§5.2 제목이 한 글자라도 다르면 바뀌었다', () {
      expect(
        detailChanged(title: '제목2', content: 'a\nb', original: original),
        isTrue,
      );
    });
    test('§5.2 본문이 다르면 바뀌었다', () {
      expect(
        detailChanged(title: '제목', content: 'a\nbc', original: original),
        isTrue,
      );
    });
    test('§5.2 쳤다 지워서 원본과 같아지면 바뀌지 않았다 (Q108)', () {
      expect(
        detailChanged(title: '제목', content: 'a\nb', original: original),
        isFalse,
      );
    });
    test('§5.2 본문의 \\r\\n 은 저장 때 \\n 이 되므로 같은 줄바꿈으로 본다', () {
      expect(
        detailChanged(title: '제목', content: 'a\r\nb', original: original),
        isFalse,
      );
    });
    test('§5.2 제목 앞뒤 공백은 자르지 않고 다른 값으로 본다 (저장 전 검증 없음)', () {
      expect(
        detailChanged(title: '제목 ', content: 'a\nb', original: original),
        isTrue,
      );
    });
  });
}
