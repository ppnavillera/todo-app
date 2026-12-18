import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/core/rules/quick_add/hash_tags.dart';

/// 「#」 태그 처리 (spec §5.7 [추정], Q119 (3), H-h, 수정안 D-16↔D-41, 4B-2 A18 기대값 표).
void main() {
  const existing = ['home', 'work', '업무'];

  test('§5.7 Q119 (3) 정책 값: 기존 태그와 같을 때만 떼어 태그로 한다', () {
    expect(quickAddHashTagsMatchExistingOnly, isTrue);
  });

  // 입력 → 저장되는 제목 · 태그 (계약 A18 표 그대로, 14줄).
  final table =
      <
        ({
          String input,
          String title,
          List<String> tags,
          String why,
          List<String> base,
        })
      >[
        (
          input: 'a #home b',
          title: 'a b',
          tags: ['home'],
          why: '낱말 전체가 #home, 떼고 공백 하나로',
          base: [],
        ),
        (
          input: '#home 장보기',
          title: '장보기',
          tags: ['home'],
          why: '맨 앞',
          base: [],
        ),
        (
          input: '장보기 #home',
          title: '장보기',
          tags: ['home'],
          why: '맨 뒤(앞뒤 공백 자름)',
          base: [],
        ),
        (
          input: '#Home 장보기',
          title: '장보기',
          tags: ['home'],
          why: '대소문자 무시, 기존 표기로',
          base: [],
        ),
        (input: '#업무 보고', title: '보고', tags: ['업무'], why: '한글', base: []),
        (input: 'C# 공부', title: 'C# 공부', tags: [], why: '# 앞이 글자', base: []),
        (input: 'a#home', title: 'a#home', tags: [], why: '# 앞이 글자', base: []),
        (
          input: '#home#work x',
          title: '#home#work x',
          tags: [],
          why: '낱말 전체 home#work 는 기존 태그가 아님',
          base: [],
        ),
        (
          input: 'a #zzz b',
          title: 'a #zzz b',
          tags: [],
          why: '기존 태그 아님(새 태그를 만들지 않는다)',
          base: [],
        ),
        (
          input: '#home #work x',
          title: 'x',
          tags: ['home', 'work'],
          why: '글 속 순서',
          base: [],
        ),
        (
          input: '#home #home x',
          title: 'x',
          tags: ['home'],
          why: '중복은 한 번',
          base: [],
        ),
        (
          input: '#home',
          title: '#home',
          tags: [],
          why: '떼면 제목이 비므로 떼지 않음',
          base: [],
        ),
        (
          input: 'a  #home   b',
          title: 'a b',
          tags: ['home'],
          why: '떼어 낸 자리 공백은 하나로',
          base: [],
        ),
        (
          input: 'x #work',
          title: 'x',
          tags: ['home', 'work'],
          why: '호출 화면 태그와 합침 (태그 보기 home)',
          base: ['home'],
        ),
      ];
  for (final c in table) {
    test(
      '§5.7 A18 표 「${c.input}」 → 제목 「${c.title}」 · ${c.tags} (${c.why})',
      () {
        final result = extractHashTags(
          c.input,
          existingTags: existing,
          baseTags: c.base,
        );
        expect(result.title, c.title);
        expect(result.tags, c.tags);
      },
    );
  }

  group('§5.7 A18 표 밖의 경계 (평가 R21)', () {
    test(
      '§5.7 R21 태그 보기(home)에서 「#home x」 → 제목 x, 태그는 home 하나 (호출 화면 태그와 글 속 태그가 같다)',
      () {
        final r = extractHashTags(
          '#home x',
          existingTags: existing,
          baseTags: ['home'],
        );
        expect(r.title, 'x');
        expect(r.tags, ['home']);
      },
    );
    test('§5.7 D-16 보강 「떼지 않으면 태그도 붙이지 않는다」: 호출 화면 태그만 남는다', () {
      final r = extractHashTags(
        '#home',
        existingTags: existing,
        baseTags: ['work'],
      );
      expect(r.title, '#home');
      expect(r.tags, ['work']);
    });
    test('§5.7 아무것도 안 떼면 입력 글자를 그대로 둔다 (앞뒤 공백도 자르지 않는다)', () {
      final r = extractHashTags('  a  b ', existingTags: existing);
      expect(r.title, '  a  b ');
      expect(r.tags, isEmpty);
    });
    test('§5.7 낱말이 # 하나뿐이면 태그가 아니다', () {
      expect(extractHashTags('a # b', existingTags: existing).title, 'a # b');
    });
    test('§5.7 태그 이름의 대소문자·앞뒤 공백 비교는 tag_name 규칙이다 (기존 태그가 대문자여도 같은 태그)', () {
      final r = extractHashTags('x #HOME', existingTags: const ['Home']);
      expect(r.tags, ['Home']);
      expect(r.title, 'x');
    });
    test('§5.7 [임시] 공백이 든 태그 이름은 낱말 규칙상 찾지 못한다', () {
      final r = extractHashTags('x #my tag', existingTags: const ['my tag']);
      expect(r.title, 'x #my tag');
      expect(r.tags, isEmpty);
    });
    test('§5.7 줄바꿈·탭도 공백으로 본다', () {
      final r = extractHashTags('x\t#home\ty', existingTags: existing);
      expect(r.title, 'x y');
      expect(r.tags, ['home']);
    });
    test('§5.7 Q119 정책을 끄면 아무것도 떼지 않고 호출 화면 태그만 남긴다', () {
      final r = extractHashTags(
        'x #home',
        existingTags: existing,
        baseTags: ['work'],
        matchExistingOnly: false,
      );
      expect(r.title, 'x #home');
      expect(r.tags, ['work']);
    });
    test('§5.7 호출 화면 태그가 둘 같은 이름(대소문자만 다름)이면 한 번만', () {
      final r = extractHashTags(
        'x',
        existingTags: existing,
        baseTags: ['home', 'HOME'],
      );
      expect(r.tags, ['home']);
    });
  });

  group('§5.7 A18 「#」 단추·후보: 낱말 찾기·넣기·고르기', () {
    test('§5.7 A18 커서가 #낱말 안(뒤쪽)이면 그 범위와 # 뒤에서 커서까지의 글자를 돌려준다', () {
      expect(
        hashTokenAt('장보기 #ho', 7),
        const HashToken(start: 4, end: 7, query: 'ho'),
      );
      expect(hashTokenAt('#', 1), const HashToken(start: 0, end: 1, query: ''));
    });
    test('§5.7 A18 커서가 낱말 한가운데면 낱말 끝까지가 범위이고 질의는 커서까지', () {
      expect(
        hashTokenAt('a #home b', 5),
        const HashToken(start: 2, end: 7, query: 'ho'),
      );
    });
    test('§5.7 A18 # 이 글자 바로 뒤(C#·a#home)이거나 낱말 밖이면 후보를 띄우지 않는다', () {
      expect(hashTokenAt('C#', 2), isNull);
      expect(hashTokenAt('a#home', 6), isNull);
      expect(hashTokenAt('a #home b', 8), isNull, reason: '커서가 공백 뒤 b 쪽');
      expect(hashTokenAt('장보기', 3), isNull);
      expect(hashTokenAt('', 0), isNull);
    });
    test('§5.7 A18 커서를 모르면(−1) 글 끝으로 본다', () {
      expect(
        hashTokenAt('x #w', -1),
        const HashToken(start: 2, end: 4, query: 'w'),
      );
    });
    test('§5.7 A18 「#」 단추: 앞이 글자면 공백을 먼저 넣고, 처음·공백 뒤면 # 만 넣는다', () {
      expect(insertHashAt('장보기', 3), (text: '장보기 #', cursor: 5));
      expect(insertHashAt('장보기 ', 4), (text: '장보기 #', cursor: 5));
      expect(insertHashAt('', 0), (text: '#', cursor: 1));
      expect(insertHashAt('ab', 1), (text: 'a #b', cursor: 3));
      expect(insertHashAt('ab', -1), (
        text: 'ab #',
        cursor: 4,
      ), reason: '커서를 모르면 글 끝');
    });
    test('§5.7 A18 후보를 고르면 #이름 과 공백 하나로 바뀌고 커서는 그 뒤에 간다', () {
      const token = HashToken(start: 4, end: 7, query: 'ho');
      expect(applyHashCandidate('장보기 #ho', token, 'home'), (
        text: '장보기 #home ',
        cursor: 10,
      ));
      const mid = HashToken(start: 2, end: 7, query: 'ho');
      expect(applyHashCandidate('a #home b', mid, 'home'), (
        text: 'a #home b',
        cursor: 8,
      ), reason: '낱말 바로 뒤가 이미 공백이면 공백을 더하지 않는다');
    });
    test('§5.7 A18 후보를 고른 글과 손으로 친 글은 저장 결과가 같다', () {
      final picked = applyHashCandidate(
        '장보기 #ho',
        const HashToken(start: 4, end: 7, query: 'ho'),
        'home',
      );
      expect(
        extractHashTags(picked.text, existingTags: existing),
        extractHashTags('장보기 #home', existingTags: existing),
      );
    });
  });
}
