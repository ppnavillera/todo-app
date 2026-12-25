import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';
import 'package:todo_app/core/rules/policies/policies.dart';

void main() {
  const emptyOpened = OpenedCopy(title: '', content: '');
  const filledOpened = OpenedCopy(title: '장보기', content: '우유');

  // 4B-1 의 표(제목 비음/있음 × 본문 비음/있음): 이 상세에서 새로 만든 빈 행으로 읽어 같은 기대를 이어 쓴다.
  group('§5.2 빈 할 일 정리 [확인] (F3 6): 제목·본문이 모두 비고 바뀐 것이 없을 때만 영구 삭제 (새로 만든 행)', () {
    bool purge(
      String title,
      String content, {
      OpenedCopy opened = emptyOpened,
      bool created = true,
      bool dependents = false,
    }) => shouldPurgeEmptyTask(
      createdInThisDetail: created,
      opened: opened,
      title: title,
      content: content,
      hasDependents: dependents,
    );

    test(
      '§5.2 F3 6 제목 비음 · 본문 비음 · 열 때도 비어 있음 → 삭제',
      () => expect(purge('', ''), isTrue),
    );
    test(
      '§5.2 제목 있음 · 본문 비음 → 삭제 안 함',
      () => expect(purge('할 일', ''), isFalse),
    );
    test(
      '§5.2 제목 비음 · 본문 있음 → 삭제 안 함 (ITEM-143: 본문만 있는 빈 제목은 남는다)',
      () => expect(purge('', '본문'), isFalse),
    );
    test('§5.2 제목 있음 · 본문 있음 → 삭제 안 함', () => expect(purge('a', 'b'), isFalse));
    test('§5.2 Q108 쳤다 지워서 열 때 사본(빈 값)과 같아지면 삭제로 판정한다 (새로 만든 행)', () {
      // 입력 중간 값은 'a' 였다가 지금은 ''. 비교는 열 때 사본과 한다.
      expect(purge('', ''), isTrue);
    });
    test(
      '§5.2 공백만 있는 제목은 비었다고 보지 않는다 (자르는 규칙이 없다, A13 ③ Q117)',
      () => expect(purge(' ', ''), isFalse),
    );
    test(
      '§5.2 공백만 있는 본문도 비었다고 보지 않는다 (A13 ③ Q117)',
      () => expect(purge('', '  '), isFalse),
    );

    // 4B-2 A13 단위 표 전체: 제목(빔/한 글자/공백) × 본문(빔/있음/공백) × 딸린 행(없음/있음 — 항목·하위 둘 다 같은 `hasDependents`).
    // 정리하는 줄은 (빔, 빔, 딸린 행 없음) 하나뿐이다 (Q117: 공백은 비었다고 보지 않는다).
    const titles = {'빔': '', '한 글자': 'a', '공백': ' '};
    const contents = {'빔': '', '있음': '메모', '공백': '  '};
    for (final t in titles.entries) {
      for (final c in contents.entries) {
        for (final dependents in [false, true]) {
          final expected = t.key == '빔' && c.key == '빔' && !dependents;
          test(
            '§5.2 A13 표: 제목 ${t.key} · 본문 ${c.key} · 딸린 행 ${dependents ? '있음' : '없음'} → ${expected ? '정리' : '남김'}',
            () => expect(
              purge(t.value, c.value, dependents: dependents),
              expected,
            ),
          );
        }
      }
    }
  });

  group('§5.2 Q124 H-r 열 때 사본과 새로 만든 행: 정리하는 경우는 넷이 모두 참일 때뿐', () {
    bool purge({
      required bool created,
      required OpenedCopy opened,
      required String title,
      required String content,
      required bool dependents,
      bool onlyNewlyCreated = true,
      bool keepsWithDependents = true,
    }) => shouldPurgeEmptyTask(
      createdInThisDetail: created,
      opened: opened,
      title: title,
      content: content,
      hasDependents: dependents,
      onlyNewlyCreated: onlyNewlyCreated,
      keepsWithDependents: keepsWithDependents,
    );

    test('§5.2 Q124 정책 값: 새로 만든 행만 정리·딸린 행이 있으면 정리하지 않는다 (기록된 값)', () {
      expect(emptyPurgeOnlyNewlyCreated, isTrue);
      expect(emptyPurgeKeepsTaskWithDependents, isTrue);
    });

    // 판정 표 전체: 열 때 사본(비어 있음/있음) × 새로 만든 행(예/아니오) × 지금(비어 있음/있음) × 딸린 행(없음/있음). 정리하는 줄은 단 하나다.
    for (final openedEmpty in [true, false]) {
      for (final created in [true, false]) {
        for (final nowEmpty in [true, false]) {
          for (final dependents in [false, true]) {
            final expected = openedEmpty && created && nowEmpty && !dependents;
            test(
              '§5.2 A12 표: 열 때 ${openedEmpty ? '비어 있음' : '있음'} · ${created ? '새로 만든 행' : '기존 행'} · '
              '지금 ${nowEmpty ? '비어 있음' : '있음'} · 딸린 행 ${dependents ? '있음' : '없음'} → ${expected ? '정리' : '정리 안 함'}',
              () => expect(
                purge(
                  created: created,
                  opened: openedEmpty ? emptyOpened : filledOpened,
                  title: nowEmpty ? '' : '조금',
                  content: nowEmpty ? '' : '글',
                  dependents: dependents,
                ),
                expected,
              ),
            );
          }
        }
      }
    }

    test(
      '§5.2 A12 기존 행의 글을 모두 지워도 정리하지 않는다 (자동 저장이 이미 끝나 자동 저장 사본이 비어 있어도)',
      () {
        // 자동 저장 사본(DetailOriginal)은 이 규칙의 입력이 아니다: 열 때 사본이 「있음」이면 영원히 있음이다.
        expect(
          purge(
            created: false,
            opened: filledOpened,
            title: '',
            content: '',
            dependents: false,
          ),
          isFalse,
        );
      },
    );

    test('§5.2 Q124 A12 ④ 비어 있던 기존 행(EmptyOld)을 열었다 닫아도 정리하지 않는다', () {
      expect(
        purge(
          created: false,
          opened: emptyOpened,
          title: '',
          content: '',
          dependents: false,
        ),
        isFalse,
      );
    });

    test('§5.2 Q124 정책을 뒤집으면(spec 원문) 기존 빈 행도 정리 대상이 된다 — 규칙이 정책을 따른다', () {
      expect(
        purge(
          created: false,
          opened: emptyOpened,
          title: '',
          content: '',
          dependents: false,
          onlyNewlyCreated: false,
        ),
        isTrue,
      );
      // 그래도 원래 글이 있던 행은 열 때 사본이 비어 있지 않아 정리하지 않는다.
      expect(
        purge(
          created: false,
          opened: filledOpened,
          title: '',
          content: '',
          dependents: false,
          onlyNewlyCreated: false,
        ),
        isFalse,
      );
    });

    test('§5.2 Q117 H-c 딸린 행 보호를 끄면 딸린 행이 있어도 정리한다 — 규칙이 정책을 따른다', () {
      expect(
        purge(
          created: true,
          opened: emptyOpened,
          title: '',
          content: '',
          dependents: true,
          keepsWithDependents: false,
        ),
        isTrue,
      );
    });
  });

  group('§5.2 날짜·반복이 있으면 정리하지 않는다 [추정]', () {
    bool purge({required bool schedule, bool? keeps}) => shouldPurgeEmptyTask(
      createdInThisDetail: true,
      opened: const OpenedCopy(title: '', content: ''),
      title: '',
      content: '',
      hasDependents: false,
      hasSchedule: schedule,
      keepsWithSchedule: keeps ?? emptyPurgeKeepsTaskWithSchedule,
    );

    test('§5.2 날짜·반복이 있는 빈 새 할 일은 남고, 없으면 정리한다', () {
      expect(emptyPurgeKeepsTaskWithSchedule, isTrue);
      expect(purge(schedule: true), isFalse);
      expect(purge(schedule: false), isTrue);
    });

    test('§5.2 정책을 끄면 날짜가 있어도 정리한다', () {
      expect(purge(schedule: true, keeps: false), isTrue);
    });
  });

  group('§5.2 4B-3 첨부가 있으면 정리하지 않는다 (A31, A20 ⑨, Q117)', () {
    bool purge({
      required int attachments,
      bool dependents = false,
      bool keepsWithDependents = true,
    }) => shouldPurgeEmptyTask(
      createdInThisDetail: true,
      opened: const OpenedCopy(title: '', content: ''),
      title: '',
      content: '',
      hasDependents: dependents,
      attachmentCount: attachments,
      keepsWithDependents: keepsWithDependents,
    );

    test(
      '§5.2 제목·본문이 비어도 첨부(올리는 중 포함) 1개가 있으면 정리하지 않는다',
      () => expect(purge(attachments: 1), isFalse),
    );
    test(
      '§5.2 첨부 0개·딸린 행 없음이면 4B-2 대로 정리한다 (회귀)',
      () => expect(purge(attachments: 0), isTrue),
    );
    test(
      '§5.2 첨부 20개여도 정리하지 않는다',
      () => expect(purge(attachments: 20), isFalse),
    );
    test(
      '§5.2 딸린 행 보호를 끄면 첨부가 있어도 정리한다 — 규칙이 정책을 따른다',
      () => expect(purge(attachments: 1, keepsWithDependents: false), isTrue),
    );
    test(
      '§5.2 첨부와 딸린 행이 함께 있어도 정리하지 않는다',
      () => expect(purge(attachments: 2, dependents: true), isFalse),
    );
  });
}
