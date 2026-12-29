import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/core/rules/quick_add/draft.dart';
import 'package:todo_app/core/rules/quick_add/returned_text.dart';
import 'package:todo_app/core/rules/schedule/schedule_draft.dart';

/// 빠른 추가 입력 보관 (spec §5.7·F2 4, Q119 (4), H-i, 4B-2 A20).
void main() {
  test('§5.7 Q119 (4) 정책 값: 앱이 켜져 있는 동안만 보관한다', () {
    expect(quickAddDraftScope, 'app-session');
  });

  test('§5.7 F2 4 ITEM-161 step 1·2 닫을 때 보관하고 다시 열면 되살린다', () {
    final drafts = QuickAddDrafts();
    drafts.keep(QuickAddDraftKey.general, '장보');
    expect(drafts.restore(QuickAddDraftKey.general), '장보');
    // 되살리기만으로는 지워지지 않는다: 또 닫아도 같은 글이 남는다.
    expect(drafts.restore(QuickAddDraftKey.general), '장보');
  });

  test('§5.7 ITEM-161 step 3 저장하면 비우고 다음에는 빈 칸이다', () {
    final drafts = QuickAddDrafts()..keep(QuickAddDraftKey.general, '장보');
    drafts.clear(QuickAddDraftKey.general);
    expect(drafts.restore(QuickAddDraftKey.general), '');
    expect(drafts.has(QuickAddDraftKey.general), isFalse);
  });

  test('§5.7 A20 빈 칸으로 닫으면 보관하지 않고 앞서 보관한 것도 지운다', () {
    final drafts = QuickAddDrafts()..keep(QuickAddDraftKey.general, '장보');
    drafts.keep(QuickAddDraftKey.general, '');
    expect(drafts.has(QuickAddDraftKey.general), isFalse);
    expect(drafts.restore(QuickAddDraftKey.general), '');
  });

  test('§5.7 R22 Q61 공백만 있는 글은 빈 칸으로 보고 보관하지 않는다', () {
    final drafts = QuickAddDrafts()..keep(QuickAddDraftKey.general, '   ');
    expect(drafts.has(QuickAddDraftKey.general), isFalse);
  });

  test('§5.7 A20 하위 할 일 전용 보관은 일반 빠른 추가와 섞이지 않는다 (따로 한 개)', () {
    final drafts = QuickAddDrafts()
      ..keep(QuickAddDraftKey.general, '일반')
      ..keep(QuickAddDraftKey.subtask, '하위');
    expect(drafts.restore(QuickAddDraftKey.general), '일반');
    expect(drafts.restore(QuickAddDraftKey.subtask), '하위');
    drafts.clear(QuickAddDraftKey.subtask);
    expect(
      drafts.restore(QuickAddDraftKey.general),
      '일반',
      reason: '하위 전용을 비워도 일반은 그대로',
    );
    expect(drafts.restore(QuickAddDraftKey.subtask), '');
  });

  test('§5.7 한 키에는 한 개만 보관한다 (나중 글이 앞 글을 대신한다)', () {
    final drafts = QuickAddDrafts()
      ..keep(QuickAddDraftKey.general, '첫째')
      ..keep(QuickAddDraftKey.general, '둘째');
    expect(drafts.restore(QuickAddDraftKey.general), '둘째');
  });

  test('§5.7 새 보관소(앱을 다시 불러온 것)는 비어 있다', () {
    expect(QuickAddDrafts().restore(QuickAddDraftKey.general), '');
  });

  group('§5.7 Q230 저장하지 못한 글을 돌려놓는다', () {
    const key = QuickAddDraftKey.general;

    test('친 글이 없으면 보낸 글 그대로, 있으면 「보낸 글 + 공백 + 친 글」', () {
      expect(QuickAddDrafts().returnedText(key, '장보기', ''), '장보기');
      expect(QuickAddDrafts().returnedText(key, '장보기', '  '), '장보기');
      expect(QuickAddDrafts().returnedText(key, '장보기', '세탁소'), '장보기 세탁소');
    });

    test('차례로 실패한 것은 보낸 순서로 앞에 쌓인다', () {
      final drafts = QuickAddDrafts()..keep(key, '우체국');
      drafts
        ..giveBack(key, '장보기')
        ..giveBack(key, '세탁소');
      expect(drafts.restore(key), '장보기 세탁소 우체국');
    });

    test('지난 실행의 글은 맨 앞이다: 먼저 돌아온 실패보다 앞이고, 뒤의 실패는 그 뒤다', () {
      final returned = ReturnedText();
      var text = returned.merge('우유', '친 글');
      text = returned.prepend('계란', text);
      expect(text, '계란 우유 친 글');
      expect(returned.merge('빵', text), '계란 우유 빵 친 글');
      expect(ReturnedText().prepend('계란', ''), '계란');
    });

    test('돌려놓은 글을 다시 보냈으면 순서 기록을 새로 시작한다', () {
      final drafts = QuickAddDrafts()..giveBack(key, '장보기');
      drafts
        ..detached(key, '장보기')
        ..keep(key, '')
        ..keep(key, '장보기')
        ..giveBack(key, '장보기 하나');
      expect(drafts.restore(key), '장보기 하나 장보기');
    });

    test('창이 열려 있으면 보관함이 아니라 그 창이 받는다', () {
      final drafts = QuickAddDrafts();
      final got = <String>[];
      ({String text, QuickAddOrigin? origin, ScheduleDraft? schedule}) receive(
        String failed,
        Object? schedule,
        Object? origin,
      ) {
        got.add(failed);
        return (text: failed, origin: null, schedule: null);
      }

      drafts.listen(key, receive);
      drafts.giveBack(key, '장보기');
      expect(got, ['장보기']);
      expect(drafts.restore(key), '');
      drafts
        ..unlisten(key, receive)
        ..giveBack(key, '세탁소');
      expect(drafts.restore(key), '세탁소');
    });

    test('보내기와 돌려놓기는 칸의 줄과 「만드는 중」 줄을 한 번에 적는다', () {
      final saved = <Map<String, Object?>>[];
      final drafts = QuickAddDrafts()..save = saved.add;
      final ticket = drafts.detached(key, '우유');
      drafts.giveBack(key, '우유', ticket: ticket);
      expect(saved, [
        {
          ticket: {'text': '우유'},
          'general': null,
        },
        {
          'general': {'text': '우유'},
          ticket: null,
        },
      ]);
    });
    test('보낸 글은 보관함에서도 뗀다: 저장을 기다리는 사이 다시 읽어도 나오지 않는다', () {
      final drafts = QuickAddDrafts()
        ..keep(
          QuickAddDraftKey.subtask,
          '장보기',
          origin: (parentId: 'p', title: '부모'),
        );
      drafts.detached(QuickAddDraftKey.subtask, '장보기');
      expect(drafts.restore(QuickAddDraftKey.subtask), '');
      expect(drafts.restoreOrigin(QuickAddDraftKey.subtask), isNull);
      expect(drafts.has(QuickAddDraftKey.subtask), isFalse);
    });
  });
}
