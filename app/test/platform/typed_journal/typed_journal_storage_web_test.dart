@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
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
    expect(createTypedJournalStorage()!.pageId, storage.pageId);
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
}
