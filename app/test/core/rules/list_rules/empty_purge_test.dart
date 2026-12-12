import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';

void main() {
  const emptyOriginal = DetailOriginal(title: '', content: '');
  const filledOriginal = DetailOriginal(title: '장보기', content: '우유');

  // 표: 제목 비음/있음 × 본문 비음/있음 × 원본 사본과 같은지
  group('§5.2 빈 할 일 정리 [확인] (F3 6): 제목·본문이 모두 비고 바뀐 것이 없을 때만 영구 삭제', () {
    test('§5.2 F3 6 제목 비음 · 본문 비음 · 원본도 비어 있음 → 삭제', () {
      expect(
        shouldPurgeEmptyTask(title: '', content: '', original: emptyOriginal),
        isTrue,
      );
    });
    test('§5.2 제목 있음 · 본문 비음 → 삭제 안 함', () {
      expect(
        shouldPurgeEmptyTask(
          title: '할 일',
          content: '',
          original: emptyOriginal,
        ),
        isFalse,
      );
    });
    test('§5.2 제목 비음 · 본문 있음 → 삭제 안 함 (ITEM-143: 본문만 있는 빈 제목은 남는다)', () {
      expect(
        shouldPurgeEmptyTask(title: '', content: '본문', original: emptyOriginal),
        isFalse,
      );
    });
    test('§5.2 제목 있음 · 본문 있음 → 삭제 안 함', () {
      expect(
        shouldPurgeEmptyTask(title: 'a', content: 'b', original: emptyOriginal),
        isFalse,
      );
    });
    test('§5.2 Q108 쳤다 지워서 원본(빈 값)과 같아지면 삭제로 판정한다', () {
      // 입력 중간 값은 'a' 였다가 지금은 ''. 비교는 원본 사본과 하므로 바뀐 것이 없다.
      expect(
        shouldPurgeEmptyTask(title: '', content: '', original: emptyOriginal),
        isTrue,
      );
    });
    test('§5.2 Q108 원래 글이 있던 할 일의 제목·본문을 모두 지우면 바뀐 것이 있어 삭제하지 않는다', () {
      expect(
        shouldPurgeEmptyTask(title: '', content: '', original: filledOriginal),
        isFalse,
      );
    });
    test('§5.2 공백만 있는 제목은 비었다고 보지 않는다 (자르는 규칙이 없다)', () {
      expect(
        shouldPurgeEmptyTask(title: ' ', content: '', original: emptyOriginal),
        isFalse,
      );
    });
  });
}
