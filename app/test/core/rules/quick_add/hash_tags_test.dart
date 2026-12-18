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
}
