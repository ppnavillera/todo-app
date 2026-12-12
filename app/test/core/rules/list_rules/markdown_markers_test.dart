import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';
import 'package:todo_app/core/rules/policies/policies.dart';

void main() {
  // 표지 판정 표 (Q107 [추정], A18): 표지 하나씩 있음 / 평범한 글·`- ` 목록 없음
  const withMarkers = <String, String>{
    '굵게 **': '이것은 **bold** 입니다',
    '밑줄 굵게 __': '이것은 __bold__ 입니다',
    '제목 # (줄 첫머리)': '# 제목\n본문',
    '인용 > (줄 첫머리)': '앞 줄\n> 인용',
    '코드 블록 ```': '```\ncode\n```',
    '이미지 ![': '앞 ![그림](a.png)',
    '링크 ](': '[링크](http://a)',
  };
  const without = <String, String>{
    '평범한 글': 'milk, eggs',
    '여러 줄 평범한 글': 'agenda 1\nagenda 2',
    '- 목록 표지는 표지가 아니다': '- 우유\n- 달걀',
    '줄 중간의 # 는 표지가 아니다': '번호 # 3 입니다',
    '줄 중간의 > 는 표지가 아니다': '3 > 2 입니다',
    '빈 본문': '',
  };

  group('§5.4 Q107 마크다운 표지 판정 (markdownMarkersForConfirm)', () {
    withMarkers.forEach((name, text) {
      test('§5.4 Q107 있음: $name', () {
        expect(hasMarkdownMarkers(text), isTrue);
      });
    });
    without.forEach((name, text) {
      test('§5.4 Q107 없음: $name', () {
        expect(hasMarkdownMarkers(text), isFalse);
      });
    });
    test('§5.4 Q107 줄바꿈이 \\r\\n 이어도 줄 첫머리 표지를 찾는다', () {
      expect(hasMarkdownMarkers('앞\r\n# 제목'), isTrue);
    });
    test(
      '§5.4 Q107 「다시 묻지 않기」는 만들지 않는다 (markdownConfirmDontAskAgain = false)',
      () {
        expect(markdownConfirmDontAskAgain, isFalse);
      },
    );
  });
}
