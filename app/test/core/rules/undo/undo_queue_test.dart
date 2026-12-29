import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/core/clock/scheduler.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/core/rules/undo/undo_queue.dart';

class _Harness {
  _Harness({FutureOr<void> Function(PendingDelete)? confirm}) {
    clock = FakeClock(DateTime.utc(2026, 12, 24, 9));
    scheduler = FakeScheduler(clock);
    queue = UndoQueue(
      clock: clock,
      scheduler: scheduler,
      confirm: confirm ?? (batch) => confirmed.add(batch.rowIds.join(',')),
      onConfirmError: (error, stack, batch) =>
          failed.add(batch.rowIds.join(',')),
      onChanged: () => changes++,
    );
  }

  late final FakeClock clock;
  late final FakeScheduler scheduler;
  late final UndoQueue queue;
  final confirmed = <String>[];
  final failed = <String>[];
  var changes = 0;

  PendingDelete delete(String id) {
    final batch = PendingDelete(rowIds: [id]);
    queue.delete(batch);
    return batch;
  }

  void wait(int ms) => scheduler.advance(Duration(milliseconds: ms));
}

AppliedChange _complete(String id) => AppliedChange(
  kind: AppliedKind.complete,
  rowIds: [id],
  before: [StatusBefore(id: id, status: 0)],
);

void main() {
  group('§5.11.7 삭제 대기와 확정', () {
    test(
      '§5.11.7 안내가 떠 있는 동안은 확정하지 않고, ${undoNoticeDuration.inMilliseconds}ms 뒤 한 번 확정한다',
      () {
        final h = _Harness();
        final batch = h.delete('a');
        expect(h.queue.hiddenIds, {'a'});
        expect(h.queue.undoTarget, same(batch));
        h.wait(undoNoticeDuration.inMilliseconds - 1);
        expect(h.confirmed, isEmpty);
        h.wait(1);
        expect(h.confirmed, ['a']);
        expect(h.queue.undoTarget, isNull);
        expect(h.queue.pending, isEmpty);
        h.wait(10000);
        expect(h.confirmed, ['a']);
      },
    );

    test('§5.11.7 시간 안에 되돌리면 대기열에서 빠질 뿐 확정이 없다', () {
      final h = _Harness();
      final batch = h.delete('a');
      h.wait(1000);
      expect(h.queue.undo(), same(batch));
      expect(h.queue.hiddenIds, isEmpty);
      expect(h.queue.undoTarget, isNull);
      h.wait(10000);
      expect(h.confirmed, isEmpty);
      expect(h.queue.undo(), isNull);
    });

    test('§5.11.7 6A A14 ↶ 는 가장 최근 묶음만 되돌리고 사라진다. 앞 묶음은 제 시간에 확정된다 (결A2)', () {
      final h = _Harness();
      h.delete('a');
      h.wait(1000);
      h.delete('b');
      expect(h.queue.hiddenIds, {'a', 'b'});
      h.queue.undo();
      expect(h.queue.undoTarget, isNull);
      expect(h.queue.hiddenIds, {'a'});
      h.wait(1999);
      expect(h.confirmed, isEmpty);
      h.wait(1);
      expect(h.confirmed, ['a']);
    });

    test('§5.11.6 §5.11.7 6A A14 삭제 대기 중에 완료하면 ↶ 는 완료를 가리키고 삭제는 제때 확정된다', () {
      final h = _Harness();
      h.delete('a');
      h.wait(2000);
      final done = _complete('b');
      h.queue.applied(done);
      expect(h.queue.undoTarget, same(done));
      h.wait(1000);
      expect(h.confirmed, ['a']);
      expect(h.queue.undoTarget, same(done), reason: '완료의 ↶ 는 자기 시간까지 남는다');
      expect(h.queue.undo(), same(done));
      expect(done.before.single.status, 0);
      expect(h.queue.undo(), isNull);
    });

    test(
      '§5.11.6 완료의 ↶ 는 ${undoNoticeDuration.inMilliseconds}ms 뒤 사라진다. 앞 완료의 예약이 뒤 것을 지우지 않는다',
      () {
        final h = _Harness();
        h.queue.applied(_complete('a'));
        h.wait(2000);
        final second = _complete('b');
        h.queue.applied(second);
        h.wait(2999);
        expect(h.queue.undoTarget, same(second));
        h.wait(1);
        expect(h.queue.undoTarget, isNull);
      },
    );

    test('§5.11.7 6A D2 완료 뒤에 지우면 ↶ 는 삭제를 가리키고, 되돌린 뒤 앞의 완료는 다시 가리키지 않는다', () {
      final h = _Harness();
      h.queue.applied(_complete('a'));
      final batch = h.delete('b');
      expect(h.queue.undo(), same(batch));
      expect(h.queue.undoTarget, isNull);
    });

    test('§5.11.7 6A A13 목록 화면이 안 보이면 가장 최근 묶음만 확정하고 앞 묶음은 자기 시간에', () {
      final h = _Harness();
      h.delete('a');
      h.wait(500);
      h.delete('b');
      h.queue.listLeft();
      expect(h.confirmed, ['b']);
      expect(h.queue.undoTarget, isNull);
      h.wait(2499);
      expect(h.confirmed, ['b']);
      h.wait(1);
      expect(h.confirmed, ['b', 'a']);
    });

    test('§5.11.7 목록 화면이 안 보여도 완료의 ↶ 는 남고, 대기 묶음이 없으면 아무 일 없다', () {
      final h = _Harness();
      final done = _complete('a');
      h.queue.applied(done);
      h.queue.listLeft();
      expect(h.confirmed, isEmpty);
      expect(h.queue.undoTarget, same(done));
    });

    test('§5.11.7 6A A107 타이머가 돌지 못했으면 다시 보일 때 시간이 지난 묶음을 바로 확정한다', () {
      final h = _Harness();
      h.delete('a');
      h.delete('b');
      h.clock.advance(const Duration(seconds: 10)); // 예약은 돌리지 않는다
      expect(h.confirmed, isEmpty);
      h.queue.listShown();
      expect(h.confirmed, ['a', 'b']);
      expect(h.queue.undoTarget, isNull);
      h.wait(10000);
      expect(h.confirmed, ['a', 'b'], reason: '밀린 예약이 다시 확정하지 않는다');
    });

    test('§5.11.7 [확인] 시간이 지났어도 아직 보이는 ↶ 를 누르면 되돌린다. 앞의 지난 묶음은 확정한다', () {
      final h = _Harness();
      h.delete('a');
      final batch = h.delete('b');
      h.clock.advance(undoNoticeDuration + const Duration(milliseconds: 1));
      expect(h.queue.undoTarget, same(batch), reason: '↶ 가 아직 보인다');
      expect(h.queue.undo(), same(batch));
      expect(h.confirmed, ['a']);
      expect(h.queue.hiddenIds, {'a'}, reason: 'b 는 다시 보인다. a 는 확정 중');
      h.wait(10000);
      expect(h.confirmed, ['a']);
    });

    test('§5.11.7 [확인] 늦게 뜬 완료의 ↶ 도 되돌린다', () {
      final h = _Harness();
      final done = _complete('a');
      h.queue.applied(done);
      h.clock.advance(const Duration(seconds: 5));
      expect(h.queue.undo(), same(done));
      expect(h.queue.undoTarget, isNull);
    });

    test('§5.11.7 6A D4 다시 보일 때 시간이 지난 완료의 ↶ 는 없앤다', () {
      final h = _Harness();
      h.queue.applied(_complete('a'));
      h.clock.advance(const Duration(seconds: 5));
      h.queue.listShown();
      expect(h.queue.undoTarget, isNull);
      expect(h.queue.undo(), isNull);
    });

    test('00 §8.5 6A A20 로그아웃은 모든 묶음을 확정하고 확정 중인 것까지 기다린다 (결A12)', () async {
      final gates = <String, Completer<void>>{};
      final h = _Harness(
        confirm: (batch) =>
            (gates[batch.rowIds.single] = Completer<void>()).future,
      );
      h.delete('a');
      h.wait(3000); // a 는 확정 중
      h.delete('b');
      h.queue.applied(_complete('c'));
      h.delete('d');
      var finished = false;
      final all = h.queue.confirmAll().then((_) => finished = true);
      expect(gates.keys, ['a', 'b', 'd']);
      expect(h.queue.undoTarget, isNull);
      gates['b']!.complete();
      gates['d']!.complete();
      await pumpEventQueue();
      expect(finished, isFalse, reason: '먼저 시작한 a 도 기다린다');
      expect(h.queue.hiddenIds, {'a'});
      gates['a']!.complete();
      await all;
      expect(finished, isTrue);
      expect(h.queue.hiddenIds, isEmpty);
    });

    test('00 §8.5 확정이 끝날 때까지 그 행은 다시 보이지 않고, 실패하면 다시 보이며 알린다', () async {
      final gate = Completer<void>();
      final h = _Harness(confirm: (_) => gate.future);
      h.delete('a');
      h.wait(3000);
      expect(h.queue.pending, isEmpty);
      expect(h.queue.hiddenIds, {'a'});
      final before = h.changes;
      gate.completeError(StateError('저장 실패'));
      await pumpEventQueue();
      expect(h.queue.hiddenIds, isEmpty);
      expect(h.failed, ['a']);
      expect(h.changes, greaterThan(before));
    });

    test('00 §8.5 로그아웃 확정이 실패하면 오류로 끝난다', () async {
      final h = _Harness(confirm: (_) => throw StateError('저장 실패'));
      h.delete('a');
      await expectLater(h.queue.confirmAll(), throwsStateError);
      expect(h.failed, ['a']);
    });

    test('§5.11.7 [확인] 강제 종료(아무것도 안 부름·dispose)면 확정하지 않는다', () {
      expect(confirmPendingDeleteOnForceClose, isFalse);
      final h = _Harness();
      h.delete('a');
      h.queue.dispose();
      h.wait(10000);
      expect(h.confirmed, isEmpty);
    });

    test('00 §8.3 6A D6 내 쓰기가 성공하면 기대 version 이 같은 대기 묶음만 올린다', () {
      final h = _Harness();
      h.queue.delete(
        PendingDelete(rowIds: ['a', 'b'], expectedVersions: {'a': 3, 'b': 5}),
      );
      h.queue.bumpExpectedVersion('a', from: 3, to: 4);
      h.queue.bumpExpectedVersion('b', from: 4, to: 9);
      expect(h.queue.pending.single.expectedVersions, {'a': 4, 'b': 5});
    });
  });

  group('§5.11.7 같은 할 일을 두 번 지우기', () {
    test('§5.11.7 [확인] 이미 대기 중인 것을 다시 지워도 ↶ 한 번에 되돌아오고 남는 흔적이 없다', () {
      final h = _Harness();
      h.delete('a');
      h.wait(200);
      h.delete('a');
      h.queue.undo();
      expect(h.queue.hiddenIds, isEmpty);
      h.wait(10000);
      expect(h.confirmed, isEmpty);
    });

    test('§5.11.7 6A A11 확정하는 중인 것을 다시 지워도 두 번 확정하지 않는다', () async {
      final gate = Completer<void>();
      var calls = 0;
      final h = _Harness(
        confirm: (_) {
          calls++;
          return gate.future;
        },
      );
      h.delete('a');
      h.wait(3000);
      h.delete('a');
      h.wait(3000);
      expect(calls, 1);
      expect(h.queue.undoTarget, isNull);
      gate.complete();
      await pumpEventQueue();
    });

    test('§5.11.7 [확인] 고른 행이 대기 중이면 그사이 자손이 늘어도 다시 받지 않는다', () {
      final h = _Harness();
      h.delete('p');
      expect(
        h.queue.delete(PendingDelete(rowIds: ['p', 'c'], rootIds: ['p'])),
        isFalse,
      );
      h.queue.undo();
      expect(h.queue.hiddenIds, isEmpty);
      h.wait(10000);
      expect(h.confirmed, isEmpty);
    });

    test('§5.11.7 결A2 자식을 지운 뒤 부모(자손 포함)를 지우는 것은 받는다', () {
      final h = _Harness();
      h.delete('c');
      h.queue.delete(PendingDelete(rowIds: ['p', 'c']));
      expect(h.queue.pending, hasLength(2));
      h.queue.undo();
      expect(h.queue.hiddenIds, {'c'});
    });
  });

  group('§5.11.7 대기열의 틈', () {
    test('00 §8.5 6A A20 로그아웃을 기다리는 사이 새로 지운 것도 확정한다 (결A12)', () async {
      final gate = Completer<void>();
      final names = <String>[];
      final h = _Harness(
        confirm: (batch) {
          names.add(batch.rowIds.single);
          return gate.future;
        },
      );
      h.delete('a');
      var finished = false;
      final all = h.queue.confirmAll().then((_) => finished = true);
      h.delete('b');
      gate.complete();
      await all;
      expect(finished, isTrue);
      expect(names, ['a', 'b']);
      expect(h.queue.pending, isEmpty);
      expect(h.queue.hiddenIds, isEmpty);
      expect(h.queue.undoTarget, isNull);
    });

    test('00 §8.3 6A D6·A17 확정하는 중인 묶음의 기대 version 도 올린다', () async {
      final gate = Completer<void>();
      int? sent;
      final h = _Harness(
        confirm: (batch) async {
          await gate.future;
          sent = batch.expectedVersions['a'];
        },
      );
      h.queue.delete(PendingDelete(rowIds: ['a'], expectedVersions: {'a': 3}));
      h.wait(3000);
      h.queue.bumpExpectedVersion('a', from: 3, to: 4);
      gate.complete();
      await pumpEventQueue();
      expect(sent, 4);
    });

    test('§5.11.7 결A11·A13 안 보임이 잇달아 와도 묶음은 하나만 확정하고, 다시 보인 뒤에는 다음 것', () {
      final h = _Harness();
      h.delete('a');
      h.delete('b');
      h.queue.listLeft();
      h.queue.listLeft();
      expect(h.confirmed, ['b']);
      h.queue.listShown();
      h.queue.listLeft();
      expect(h.confirmed, ['b', 'a']);
    });

    test('00 §8.5 confirm 이 처음 await 하기 전에도 그 행은 숨겨져 있다', () {
      late _Harness h;
      Set<String>? seen;
      h = _Harness(confirm: (_) => seen = h.queue.hiddenIds);
      h.delete('a');
      h.wait(3000);
      expect(seen, {'a'});
    });

    test('§5.11.7 치운(dispose) 뒤에 확정이 끝나면 화면에 알리지 않는다', () async {
      final gate = Completer<void>();
      final h = _Harness(confirm: (_) => gate.future);
      h.delete('a');
      h.wait(3000);
      h.queue.dispose();
      final before = h.changes;
      gate.complete();
      await pumpEventQueue();
      expect(h.changes, before);
    });

    test('§5.11.7 6A D5 치운(dispose) 뒤에는 삭제를 받지 않고 확정하지 않는다', () {
      final h = _Harness();
      h.queue.dispose();
      expect(h.queue.delete(PendingDelete(rowIds: ['a'])), isFalse);
      expect(h.queue.hiddenIds, isEmpty);
      expect(h.queue.undoTarget, isNull);
      h.wait(10000);
      expect(h.confirmed, isEmpty);
    });

    test('§5.11.7 6A D5 지난 묶음을 확정하는 중에 치우면 새 삭제를 받지 않는다', () {
      late final _Harness h;
      final calls = <String>[];
      h = _Harness(
        confirm: (batch) {
          calls.add(batch.rowIds.single);
          h.queue.dispose();
        },
      );
      h.delete('a');
      h.clock.advance(undoNoticeDuration);
      expect(h.queue.delete(PendingDelete(rowIds: ['b'])), isFalse);
      expect(h.queue.hiddenIds, isNot(contains('b')));
      expect(h.queue.undoTarget, isNull);
      h.wait(10000);
      expect(calls, ['a']);
    });

    test('§5.11.7 치운(dispose) 뒤의 완료는 ↶ 가 가리키지 않는다', () {
      final h = _Harness();
      h.queue.dispose();
      h.queue.applied(_complete('a'));
      expect(h.queue.undoTarget, isNull);
    });

    test('§5.11.7 지난 묶음을 확정하는 중에 치우면 완료도 ↶ 가 가리키지 않는다', () {
      late final _Harness h;
      h = _Harness(confirm: (_) => h.queue.dispose());
      h.delete('a');
      h.clock.advance(undoNoticeDuration);
      h.queue.applied(_complete('b'));
      expect(h.queue.undoTarget, isNull);
    });

    test('§5.11.7 confirm 이 바로 목록을 다시 보였다고 알려도 지난 묶음을 한 번씩만 확정한다', () {
      late final _Harness h;
      final calls = <String>[];
      h = _Harness(
        confirm: (batch) {
          calls.add(batch.rowIds.single);
          h.queue.listShown();
        },
      );
      h.delete('a');
      h.delete('b');
      // 예약이 돌기 전에 시간만 지나, 다시 보일 때 둘을 한꺼번에 확정한다.
      h.clock.advance(undoNoticeDuration);
      h.queue.listShown();
      expect(calls, ['a', 'b']);
    });
  });

  group('§5.11.7 50개 확인·화면 이탈 범위', () {
    test('§5.11.7 [확인] 49개는 바로, 50개부터 확인 창', () {
      expect(needsDeleteConfirm(49), isFalse);
      expect(needsDeleteConfirm(50), isTrue);
    });

    test('§5.11.7 결A15 앱 숨김·설정·전체 화면 상세만 「목록 화면이 안 보임」이다', () {
      expect(
        {
          for (final c in ListCover.values)
            if (leavesList(c)) c,
        },
        {
          ListCover.appHidden,
          ListCover.settingsScreen,
          ListCover.fullScreenDetail,
        },
      );
    });
  });
}
