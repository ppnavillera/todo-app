import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';

import '../../support/conflict_steps.dart';
import '../../support/sync_harness.dart';

/// 당겨온 남의 본문 위에 아직 못 보낸 내 본문이 있는 채로 앱을 다시 켜고 모드를 바꾼다 (00 §8.3, 3C 재검수 E2).
/// 다시 연 뒤 보내는 것은 서버 값이고, 다시 켠 뒤 새로 친 글은 내 글이 이긴다. 어느 쪽이든 진 글은 보관하고 알린다.
void main() {
  Future<void> typeBody(ConflictBed b, String text) async {
    final row = (await b.h.localTask('x'))!;
    await b.h.engine.updateTask(
      'x',
      {'content': text},
      autosave: true,
      seen: {'content': '${row['content']}'},
    );
  }

  /// 「우유」에서 시작한다. `내 4` 는 서버에 반영되고 응답이 늦거나([late]) 아예 못 갔고, 그 사이 남이 「남의 글」을 써서
  /// 당겨왔다. 이 뒤로 보내기는 막혀 있다.
  /// [typedOn] 이면 당겨온 뒤 이어서 「내 5」를 친다(못 보낸다). 그 뒤 [restart] 면 앱을 다시 켠다.
  Future<ConflictBed> pulled({
    required bool late,
    required bool restart,
    bool typedOn = false,
  }) async {
    final b = await ConflictBed.start(kind: 'text');
    final r = b.h.remote;
    if (late) {
      r.applyThenHangUpdates = 1;
    } else {
      r.updateErrors.add(const RemoteException.network());
    }
    await b.h.engine.updateTask(
      'x',
      {'content': '내 4'},
      autosave: true,
      seen: {'content': '우유'},
    );
    await pumpEventQueue(times: 30);
    b.other('tasks', 'x', {'content': '남의 글'});
    r.updateErrors.clear();
    await b.h.engine.pull();
    r.updateErrors.addAll(List.filled(9, const RemoteException.network()));
    r.rpcErrors.add(const RemoteException.network());
    if (typedOn) {
      await typeBody(b, '내 5');
      await pumpEventQueue(times: 10);
    }
    if (restart) {
      final old = b.h;
      old.engine.dispose();
      var made = 0;
      b.h = SyncHarness.create(
        store: old.store,
        remote: old.remote,
        clock: old.clock,
        newId: () => 'again-${++made}',
      );
      b.h.engine.notices.listen(b.notices.add);
    }
    r.applyThenHangUpdates = 0;
    return b;
  }

  Future<void> reconnect(ConflictBed b, {bool answer = false}) async {
    // 다시 켜지 않았으면 늦던 응답이 온다. 다시 켠 경우는 그 응답을 받을 앱이 없다.
    if (answer) {
      for (final c in b.h.remote.hung) {
        if (!c.isCompleted) {
          c.complete();
        }
      }
    }
    b.h.remote.updateErrors.clear();
    b.h.remote.rpcErrors.clear();
    for (var i = 0; i < 4; i++) {
      await b.online();
    }
  }

  /// 끝난 뒤: 대기열이 비고 로컬이 서버와 같다.
  Future<void> expectSettled(ConflictBed b) async {
    expect([
      for (final e in await b.h.store.queueEntries())
        if (e.status != queueHeld) '${e.kind} ${e.status}',
    ], isEmpty);
    final local = (await b.h.localTask('x'))!;
    final server = b.h.remote.serverTaskById('x')!;
    for (final field in ['kind', 'content']) {
      expect(local[field], server[field], reason: field);
    }
  }

  for (final late in [true, false]) {
    for (final typedOn in [true, false]) {
      final how = '${late ? '늦은 응답' : '못 보낸 저장'}${typedOn ? ' 뒤 이어 침' : ''}';
      final mine = typedOn ? '내 5' : '내 4';
      Future<ConflictBed> reopened() =>
          pulled(late: late, restart: true, typedOn: typedOn);

      test(
        '§5.4 §8.3 $how · 다시 켜고 체크리스트로 바꿨다 되돌리면 남의 본문이 남고 내 글을 보관한다',
        () async {
          final b = await reopened();
          await b.h.engine.switchToChecklist('x');
          await pumpEventQueue(times: 3);
          await b.h.engine.switchToText('x');
          await reconnect(b);
          expect(b.serverValue('tasks', 'x', 'kind'), 'text');
          expect(b.serverValue('tasks', 'x', 'content'), '남의 글');
          expect(await b.held('content'), [mine]);
          expect(b.notices, hasLength(1));
          await expectSettled(b);
          await b.dispose();
        },
      );

      test('§5.4 §8.3 $how · 다시 켜고 체크리스트로만 바꾸면 남의 본문이 남고 안내는 한 번', () async {
        final b = await reopened();
        await b.h.engine.switchToChecklist('x');
        await reconnect(b);
        expect(b.serverValue('tasks', 'x', 'kind'), 'checklist');
        expect(b.serverValue('tasks', 'x', 'content'), '남의 글');
        expect(await b.held('content'), [mine]);
        expect(b.notices, hasLength(1));
        await expectSettled(b);
        await b.dispose();
      });

      test('§5.4 §8.3 $how · 항목을 고친 뒤 되돌려도 고친 글까지 보관한다', () async {
        final b = await reopened();
        await b.h.engine.switchToChecklist('x');
        final item = (await b.h.store.allRows('checklist_items')).single;
        await b.h.engine.renameChecklistItem(
          item['id']! as String,
          '고친 항목',
          seen: mine,
        );
        await b.h.engine.switchToText('x');
        await reconnect(b);
        expect(b.serverValue('tasks', 'x', 'content'), '남의 글');
        expect(await b.held('content'), containsAll([mine, '고친 항목']));
        expect(b.notices, isNotEmpty);
        await expectSettled(b);
        await b.dispose();
      });

      // 진 글마다 한 번이다: 다시 켜기 전의 내 글이 서버에 지고, 남의 글이 새로 친 글에 진다.
      for (final back in [true, false]) {
        test(
          '§5.4 §8.3 $how · 다시 켜고 ${back ? '바꿨다 되돌린' : '체크리스트로 바꾼'} 뒤 새로 친 본문은 이기고 남의 본문을 보관한다',
          () async {
            final b = await reopened();
            await b.h.engine.switchToChecklist('x');
            if (back) {
              await b.h.engine.switchToText('x');
            }
            await typeBody(b, '내 6');
            await reconnect(b);
            expect(b.serverValue('tasks', 'x', 'content'), '내 6');
            expect(await b.held('content'), containsAll([mine, '남의 글']));
            expect(b.notices, hasLength(2));
            await expectSettled(b);
            await b.dispose();
          },
        );
      }
    }

    test(
      '§5.4 §8.3 ${late ? '늦은 응답' : '못 보낸 저장'} 뒤 이어 침 · 다시 켜지 않았으면 치던 내 글이 이기고 남의 본문을 보관한다',
      () async {
        final b = await pulled(late: late, restart: false, typedOn: true);
        await b.h.engine.switchToChecklist('x');
        await b.h.engine.switchToText('x');
        await reconnect(b, answer: true);
        expect(b.serverValue('tasks', 'x', 'content'), '내 5');
        expect(await b.held('content'), contains('남의 글'));
        expect(b.notices, isNotEmpty);
        await expectSettled(b);
        await b.dispose();
      },
    );
  }

  // Q236: 그 사이 남이나 내가 그 할 일의 다른 칸을 바꾸면, 취소된 전환·되돌리기의 본문·만들어지지 않은 항목의 지우기가
  // 저마다 알렸다 (「저장 못 함」 포함 네 번).
  for (final (who, mine, theirs) in [
    ('남이 우선순위를 바꿈', false, true),
    ('내가 우선순위를 먼저 고침', true, false),
    ('둘 다', true, true),
  ]) {
    test('§5.4 §8.3 다시 켜고 체크리스트로 바꿨다 되돌림, $who · 안내는 한 번', () async {
      final b = await pulled(late: false, restart: true);
      if (mine) {
        await b.h.engine.updateTask('x', {'priority': 3});
      }
      await b.h.engine.switchToChecklist('x');
      await b.h.engine.switchToText('x');
      await pumpEventQueue(times: 10);
      if (theirs) {
        b.other('tasks', 'x', {'priority': 2});
      }
      await reconnect(b);
      expect(b.serverValue('tasks', 'x', 'content'), '남의 글');
      expect(await b.held('content'), ['내 4']);
      expect([for (final n in b.notices) n.kind.name], ['changedElsewhere']);
      await expectSettled(b);
      expect(await b.h.store.allRows('checklist_items'), isEmpty);
      await b.dispose();
    });
  }

  // 전환이 먼저 대기열에 서고, 그 뒤에 남의 본문을 당겨와 이어 친 순서 (전환은 서버에서 충돌한다). 앞의 본문 수정이 아직
  // 대기열에 있으면 당겨온 뒤에도 화면은 내 글이라, 남의 본문을 보지 못한 채 친다.
  group('§5.4 §8.3 바꾼 뒤에 남의 본문을 당겨오고 다시 켠 순서', () {
    Future<ConflictBed> switchedThenPulled({
      bool edited = true,
      bool restart = true,
    }) async {
      final b = await ConflictBed.start(kind: 'text');
      final r = b.h.remote;
      r.updateErrors.addAll(List.filled(20, const RemoteException.network()));
      r.rpcErrors.add(const RemoteException.network());
      if (edited) {
        await typeBody(b, '내 1');
      }
      await b.h.engine.switchToChecklist('x');
      await pumpEventQueue(times: 10);
      b.other('tasks', 'x', {'content': '남의 글'});
      await b.h.engine.pull();
      await typeBody(b, '내 4');
      await pumpEventQueue(times: 10);
      if (!restart) {
        return b;
      }
      final old = b.h;
      old.engine.dispose();
      var made = 0;
      b.h = SyncHarness.create(
        store: old.store,
        remote: old.remote,
        clock: old.clock,
        newId: () => 'again-${++made}',
      );
      b.h.engine.notices.listen(b.notices.add);
      return b;
    }

    // Q227: 앞 본문 수정의 충돌, 취소된 전환, 뒤 본문의 충돌로 세 번이던 것. 취소된 전환의 안내만 뺀다.
    test('§8.3 안내는 진 글마다 한 번, 두 번이다', () async {
      final b = await switchedThenPulled();
      await reconnect(b);
      expect(b.serverValue('tasks', 'x', 'content'), '남의 글');
      expect(await b.held('content'), containsAll(['내 1', '내 4']));
      expect(b.notices, hasLength(2));
      await expectSettled(b);
      await b.dispose();
    });

    test('§8.3 앞 안내를 들은 화면이 없었으면 취소된 전환을 알린다', () async {
      final b = await switchedThenPulled();
      final old = b.h;
      old.engine.dispose();
      b.h = SyncHarness.create(
        store: old.store,
        remote: old.remote,
        clock: old.clock,
        newId: () => 'third',
      );
      // 화면이 뜨기 전에 앞 본문만 보내진다. 전환은 아직 못 간다.
      b.h.remote.updateErrors.clear();
      b.h.remote.rpcErrors
        ..clear()
        ..addAll(List.filled(20, const RemoteException.network()));
      await b.online();
      expect(await b.held('content'), contains('내 1'));
      b.notices.clear();
      b.h.engine.notices.listen(b.notices.add);
      await reconnect(b);
      // 취소된 전환의 것과 뒤 본문이 진 것.
      expect(b.notices, hasLength(2));
      await expectSettled(b);
      await b.dispose();
    });

    test('새로 치지 않으면 남의 본문이 남고 내 글을 보관한다', () async {
      final b = await switchedThenPulled();
      await reconnect(b);
      expect(b.serverValue('tasks', 'x', 'content'), '남의 글');
      expect(await b.held('content'), contains('내 4'));
      expect(b.notices, isNotEmpty);
      await expectSettled(b);
      await b.dispose();
    });

    test('다시 켠 뒤 새로 친 본문은 이기고 남의 본문을 보관한다', () async {
      final b = await switchedThenPulled();
      await typeBody(b, '내 6');
      await reconnect(b);
      expect(b.serverValue('tasks', 'x', 'content'), '내 6');
      expect(await b.held('content'), contains('남의 글'));
      expect(b.notices, isNotEmpty);
      await expectSettled(b);
      await b.dispose();
    });

    test('앞선 본문 수정이 없었으면 당겨온 남의 본문이 화면에 보였다: 그 위에 친 글이 이긴다', () async {
      for (final restart in [true, false]) {
        final b = await switchedThenPulled(edited: false, restart: restart);
        await reconnect(b);
        expect(
          b.serverValue('tasks', 'x', 'content'),
          '내 4',
          reason: 'restart=$restart',
        );
        expect(await b.held('content'), isEmpty, reason: 'restart=$restart');
        expect(
          b.notices,
          hasLength(1),
          reason: 'restart=$restart',
        ); // 바꾸기가 안 됐다
        await expectSettled(b);
        await b.dispose();
      }
    });

    test('다시 켜지 않았으면 치던 글이 이기고 남의 본문을 보관한다', () async {
      final b = await switchedThenPulled(restart: false);
      await reconnect(b);
      expect(b.serverValue('tasks', 'x', 'content'), '내 4');
      expect(await b.held('content'), contains('남의 글'));
      expect(b.notices, isNotEmpty);
      await expectSettled(b);
      await b.dispose();
    });

    // 합친 뒤의 겹침(E2 × 5A 일정 묶음): 이 순서의 뒤 수정에는 「이미 알렸다」가 적혀, 진 글이 새로 보관되지 않고 글 필드만
    // 졌으면 안내를 생략한다. 뒤에 고친 날짜가 남의 날짜에 졌으면 생략하면 안 된다.
    test('뒤에 고친 날짜가 남이 바꾼 날짜에 지면 안내가 하나 더 있다', () async {
      Future<ConflictBed> run(Map<String, Object?> theirs) async {
        final b = await switchedThenPulled(edited: false);
        await b.h.engine.updateTask('x', {
          'due_local': '2027-03-12T00:00',
          'is_all_day': true,
          'is_floating': false,
          'time_zone': 'Asia/Seoul',
        });
        await pumpEventQueue(times: 10);
        b.other('tasks', 'x', theirs);
        await reconnect(b);
        expect(b.serverValue('tasks', 'x', 'content'), '내 4');
        expect(
          (await b.h.localTask('x'))!['due_local'],
          b.serverValue('tasks', 'x', 'due_local'),
        );
        await expectSettled(b);
        return b;
      }

      // 남이 날짜가 아닌 것을 바꾸면 내 날짜가 들어가고, 안내는 취소된 전환의 것 하나다.
      final other = await run({'priority': 2});
      expect(other.serverValue('tasks', 'x', 'due_local'), '2027-03-12T00:00');
      expect(other.notices, hasLength(1));
      await other.dispose();

      final date = await run({
        'due_local': '2027-03-20T00:00:00',
        'is_all_day': true,
        'is_floating': false,
        'time_zone': 'Asia/Seoul',
      });
      expect(
        date.serverValue('tasks', 'x', 'due_local'),
        '2027-03-20T00:00:00',
      );
      expect(date.notices, hasLength(2));
      await date.dispose();
    });
  });
}
