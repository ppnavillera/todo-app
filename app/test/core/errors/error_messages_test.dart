import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/errors/error_messages.dart';

void main() {
  group('§7.1 영구 거절의 화면 문구 표 (4A-2 권장 수정 4, K6 (가), A64)', () {
    test('§7.1 Q6 LIMIT_EXCEEDED(목록) = 「무료 목록의 개수 제한에 도달했습니다.」', () {
      expect(
        serverRejectionText('LIMIT_EXCEEDED', target: RejectedTarget.list),
        '무료 목록의 개수 제한에 도달했습니다.',
      );
    });

    test(
      '§7.1 Q7 LIMIT_EXCEEDED(할 일) = 「…최대 {Pro 한도}개의 할 일을 추가하세요.」 — 한도는 읽은 값을 넣는다 (999 를 코드에 적지 않음)',
      () {
        expect(
          serverRejectionText(
            'LIMIT_EXCEEDED',
            target: RejectedTarget.task,
            proTaskLimit: 999,
          ),
          '죄송합니다. 할일의 개수 제한에 도달했습니다. 지금 업그레이드하여 최대 999개의 할 일을 추가하세요.',
        );
        expect(
          serverRejectionText(
            'LIMIT_EXCEEDED',
            target: RejectedTarget.task,
            proTaskLimit: 500,
          ),
          '죄송합니다. 할일의 개수 제한에 도달했습니다. 지금 업그레이드하여 최대 500개의 할 일을 추가하세요.',
        );
      },
    );

    test('§7.1 Q7 Pro 한도를 모르면(읽은 값 없음) 한도 숫자를 지어내지 않고 「저장하지 못했습니다」', () {
      expect(
        serverRejectionText('LIMIT_EXCEEDED', target: RejectedTarget.task),
        '저장하지 못했습니다',
      );
    });

    test('§7.1 Q7 LIMIT_EXCEEDED 인데 대상이 목록도 할 일도 아니면(태그 등) 「저장하지 못했습니다」', () {
      expect(serverRejectionText('LIMIT_EXCEEDED'), '저장하지 못했습니다');
      expect(
        serverRejectionText(
          'LIMIT_EXCEEDED',
          target: RejectedTarget.other,
          proTaskLimit: 999,
        ),
        '저장하지 못했습니다',
      );
    });

    test('§7.1 Q7 LIST_CLOSED = 「보관된 목록의 작업은 편집할 수 없습니다.」, 노트는 「…메모는…」', () {
      expect(serverRejectionText('LIST_CLOSED'), '보관된 목록의 작업은 편집할 수 없습니다.');
      expect(
        serverRejectionText('LIST_CLOSED', isNote: true),
        '보관된 목록의 메모는 편집할 수 없습니다.',
      );
    });

    test('§7.1 Q7 ① IN_TRASH = 「휴지통의 작업은 편집할 수 없습니다.」, 노트는 「휴지통의 노트는…」', () {
      expect(serverRejectionText('IN_TRASH'), '휴지통의 작업은 편집할 수 없습니다.');
      expect(
        serverRejectionText('IN_TRASH', isNote: true),
        '휴지통의 노트는 편집할 수 없습니다.',
      );
    });

    test('§7.1 Q61 그 밖의 코드·모르는 코드·코드 없음 = 「저장하지 못했습니다」, 코드 글자가 화면 글자에 없다', () {
      for (final code in [
        'VALIDATION',
        'NOT_FOUND',
        'VERSION_CONFLICT',
        'PT4',
        'ERROR',
        'SOMETHING_ELSE',
        'limit_exceeded',
        '',
        null,
      ]) {
        final text = serverRejectionText(code);
        expect(text, '저장하지 못했습니다', reason: '$code');
        expect(text.contains('_'), isFalse);
      }
    });

    test(
      '§5.5 Q120 (1) [임시] DEPTH_EXCEEDED = 「하위 할일은 더 이상 추가할 수 없습니다.」 (조상 4개일 때의 안내와 같은 글)',
      () {
        expect(
          serverRejectionText('DEPTH_EXCEEDED'),
          '하위 할일은 더 이상 추가할 수 없습니다.',
        );
        expect(
          serverRejectionText('DEPTH_EXCEEDED', target: RejectedTarget.task),
          depthRejectionText,
        );
      },
    );

    test('§7.1 코드 앞뒤 공백은 무시한다 (오류 메시지는 트림해 저장된다)', () {
      expect(
        serverRejectionText(' LIMIT_EXCEEDED ', target: RejectedTarget.list),
        '무료 목록의 개수 제한에 도달했습니다.',
      );
    });

    test('§7.1 대상 테이블 이름 → 대상: lists = 목록, tasks = 할 일, 나머지·모름 = 그 밖', () {
      expect(rejectedTargetOfTable('lists'), RejectedTarget.list);
      expect(rejectedTargetOfTable('tasks'), RejectedTarget.task);
      expect(rejectedTargetOfTable('tags'), RejectedTarget.other);
      expect(rejectedTargetOfTable(null), RejectedTarget.other);
    });

    test(
      '§4.1 Q7 4B-1 LIMIT_EXCEEDED(체크리스트 항목) = 「…하위 할일의 개수 제한…할일마다 최대 {Pro 한도}개의 하위 할일을…」 — 한도는 읽은 값',
      () {
        expect(
          serverRejectionText(
            'LIMIT_EXCEEDED',
            target: RejectedTarget.checklistItem,
            proChecklistLimit: 199,
          ),
          '죄송합니다. 하위 할일의 개수 제한에 도달했습니다. 지금 업그레이드하여 할일마다 최대 199개의 하위 할일을 추가하세요.',
        );
        expect(
          serverRejectionText(
            'LIMIT_EXCEEDED',
            target: RejectedTarget.checklistItem,
            proChecklistLimit: 50,
          ),
          '죄송합니다. 하위 할일의 개수 제한에 도달했습니다. 지금 업그레이드하여 할일마다 최대 50개의 하위 할일을 추가하세요.',
        );
        expect(
          serverRejectionText(
            'LIMIT_EXCEEDED',
            target: RejectedTarget.checklistItem,
          ),
          '저장하지 못했습니다',
          reason: '한도를 모르면 숫자를 지어내지 않는다',
        );
      },
    );

    test('§4.1 4B-1 대상 테이블 checklist_items = 체크리스트 항목', () {
      expect(
        rejectedTargetOfTable('checklist_items'),
        RejectedTarget.checklistItem,
      );
    });
  });

  group('§5.8 Q7 결정 ② 첨부 한도 문구 (ITEM-155, 4B-3 A19 ⑮)', () {
    test('§5.8 할 일당 첨부 한도 = 「죄송합니다. 해당 할 일의 첨부파일의 개수가 이미 초과되었습니다.」', () {
      expect(
        attachmentPerTaskLimitText,
        '죄송합니다. 해당 할 일의 첨부파일의 개수가 이미 초과되었습니다.',
      );
    });

    test('§5.8 하루 업로드 한도: 앞 %d = 오늘 더 올릴 수 있는 수, 뒤 %d = 하루 한도 (값은 인자에서 채운다)', () {
      expect(
        attachmentDailyLimitText(remaining: 0, limit: 1),
        '죄송합니다, 오늘은 0개의 첨부 파일을 더 업로드할 수 있습니다 (일일 첨부 파일 제한: 1개)',
      );
      expect(
        attachmentDailyLimitText(remaining: 0, limit: 199),
        '죄송합니다, 오늘은 0개의 첨부 파일을 더 업로드할 수 있습니다 (일일 첨부 파일 제한: 199개)',
      );
      expect(
        attachmentDailyLimitText(remaining: 3, limit: 7),
        '죄송합니다, 오늘은 3개의 첨부 파일을 더 업로드할 수 있습니다 (일일 첨부 파일 제한: 7개)',
        reason: '숫자는 코드에 박혀 있지 않고 인자 값 그대로 들어간다',
      );
    });
  });
}
