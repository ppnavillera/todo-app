@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/sync/typed_journal.dart';
import 'package:todo_app/platform/typed_journal/typed_journal_storage.dart';

/// 실제 브라우저의 `localStorage`·Web Locks (Q176). `flutter test --platform chrome test/platform/typed_journal` 로 돌린다.
void main() {
  test('§5.2 Q176 적고 읽고 지운다', () {
    final storage = createTypedJournalStorage()!;
    storage.write('todo.typed.v1|t|k', '한글 "글"');
    expect(storage.read('todo.typed.v1|t|k'), '한글 "글"');
    expect(storage.keys(), contains('todo.typed.v1|t|k'));
    storage.remove('todo.typed.v1|t|k');
    expect(storage.read('todo.typed.v1|t|k'), isNull);
    // 묶음(로그인)마다 새 장치다.
    expect(createTypedJournalStorage()!.pageId, isNot(storage.pageId));
  });

  test('§8.1 Q176 살아 있는 페이지의 것은 하지 않고, 죽은 페이지의 것은 한 곳만 한다', () async {
    final storage = createTypedJournalStorage()!;
    await Future<void>.delayed(const Duration(milliseconds: 50));
    var ran = 0;
    await storage.whenGone(storage.pageId, () async => ran++);
    expect(ran, 0, reason: '이 페이지는 살아 있다');
    var second = 0;
    await storage.whenGone('gone-page', () async {
      ran++;
      await storage.whenGone('gone-page', () async => second++);
    });
    expect((ran, second), (1, 0));
    await storage.whenGone('gone-page', () async => ran++);
    expect(ran, 2, reason: '끝나면 잠금을 놓는다');
  });

  test('§8.1 Q176 닫은 장치의 것은 같은 탭의 새 장치가 처리한다', () async {
    final first = createTypedJournalStorage()!;
    final second = createTypedJournalStorage()!;
    await Future<void>.delayed(const Duration(milliseconds: 50));
    var ran = 0;
    await second.whenGone(first.pageId, () async => ran++);
    expect(ran, 0, reason: '아직 살아 있다');
    first.release();
    first.release(); // 두 번 불러도 된다
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await second.whenGone(first.pageId, () async => ran++);
    expect(ran, 1);
    await first.whenGone(second.pageId, () async => ran++);
    expect(ran, 1, reason: '새 장치는 살아 있다');
  });

  test('§5.2 Q176 처리 중 던지면 잠금을 놓는다', () async {
    final storage = createTypedJournalStorage()!;
    await expectLater(
      storage.whenGone('broken', () async => throw StateError('x')),
      throwsA(anything),
    );
    var ran = 0;
    await storage.whenGone('broken', () async => ran++);
    expect(ran, 1);
  });

  TypedJournal journalFor(String user) => TypedJournal(
    storage: createTypedJournalStorage()!,
    userId: user,
    enabled: () => true,
  );

  List<String> records(String user) => [
    for (final key in createTypedJournalStorage()!.keys())
      if (key.startsWith('todo.typed.v1|$user|')) key,
  ];

  Future<List<String>> replayed(TypedJournal journal) async {
    final texts = <String>[];
    await journal.replayGone((entries, done) async {
      for (final entry in entries) {
        texts.add(entry.text);
        done(entry);
      }
    });
    return texts;
  }

  test('§5.2 Q176 세션이 닫히면 줄은 남고, 같은 탭의 다음 묶음이 저장한다', () async {
    final first = journalFor('web-a');
    first.forTask('x').typeAdd('달걀');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(await replayed(journalFor('web-a')), isEmpty, reason: '살아 있다');
    first.close();
    first.forTask('x').typeAdd('닫힌 뒤');
    expect(records('web-a'), hasLength(1));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(await replayed(journalFor('web-a')), ['달걀']);
    expect(records('web-a'), isEmpty);
  });

  test('§8.1 Q176 탭 1 에서 로그아웃하면 탭 2 는 다시 적지 않고, 새 로그인은 적는다', () async {
    final first = journalFor('web-b');
    final second = journalFor('web-b').forTask('x')
      ..type('title', '탭 2', base: '제목');
    first.eraseForLogout();
    expect(records('web-b'), isEmpty);
    second
      ..submitted('title', '탭 2')
      ..type('title', '탭 2 더', base: '제목')
      ..typeAdd('항목');
    expect(records('web-b'), isEmpty);
    journalFor('web-b').forTask('x').typeAdd('새 글');
    expect(records('web-b'), hasLength(1));
    // 다른 계정으로 들어오면 지운다.
    journalFor('web-c').eraseOtherUsers();
    expect(records('web-b'), isEmpty);
  });
}
