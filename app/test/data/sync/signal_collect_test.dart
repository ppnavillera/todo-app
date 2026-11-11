@TestOn('vm')
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';

import '../../support/rows.dart';
import '../../support/sync_harness.dart';

void main() {
  late SyncHarness h;

  setUp(() async {
    h = SyncHarness.create();
    await h.seedInbox();
    h.engine.start();
    await h.engine.idle();
    h.remote.fetches.clear();
  });

  tearDown(() => h.dispose());

  Duration ms(int v) => Duration(milliseconds: v);

  group('00 §8.1 실시간 신호는 짧게 모았다가 한 번 당겨온다', () {
    test('§8.1 신호 3개가 0·100·250ms 에 오면 당겨오기는 300ms 시점에 한 번이고 299ms 에는 0번이다', () async {
      expect(signalCollectMs, 300, reason: '모으기 시간은 policies 상수');
      h.remote.emitSignal(); // 0ms
      h.scheduler.advance(ms(100));
      h.remote.emitSignal(); // 100ms
      h.scheduler.advance(ms(150));
      h.remote.emitSignal(); // 250ms
      h.scheduler.advance(ms(49)); // 299ms
      await h.engine.idle();
      expect(h.remote.fetchCount('tasks'), 0);

      h.scheduler.advance(ms(1)); // 300ms
      await h.engine.idle();
      expect(h.remote.fetchCount('tasks'), 1, reason: '첫 신호부터 고정 300ms, 한 번만');
    });

    test('§8.1 모으기 창은 첫 신호부터 고정이라 이후 신호로 다시 세지 않는다 (Q31 (2))', () async {
      h.remote.emitSignal(); // 0ms
      h.scheduler.advance(ms(200));
      h.remote.emitSignal(); // 200ms — 창이 300ms 로 늘어나지 않는다
      h.scheduler.advance(ms(100)); // 300ms
      await h.engine.idle();
      expect(h.remote.fetchCount('tasks'), 1);
    });

    test('§8.1 당겨온 뒤 온 다음 신호는 새 모으기 창을 연다', () async {
      h.remote.emitSignal();
      h.scheduler.advance(ms(300));
      await h.engine.idle();
      expect(h.remote.fetchCount('tasks'), 1);

      h.remote.emitSignal();
      h.scheduler.advance(ms(299));
      await h.engine.idle();
      expect(h.remote.fetchCount('tasks'), 1);
      h.scheduler.advance(ms(1));
      await h.engine.idle();
      expect(h.remote.fetchCount('tasks'), 2);
    });

    test('§8.1 당겨오는 도중 온 신호는 끝난 뒤 한 번 더 당겨온다', () async {
      final gate = Completer<void>();
      h.remote.fetchGate = gate;
      h.remote.emitSignal();
      h.scheduler.advance(ms(300)); // 당겨오기 시작, 응답 대기
      await pumpEventQueue();
      expect(h.remote.fetchCount('tasks'), 0, reason: 'lists 읽기에서 멈춰 있다');

      h.remote.emitSignal(); // 당겨오는 도중의 신호
      h.remote.emitSignal();
      h.remote.fetchGate = null;
      gate.complete();
      await h.engine.idle();
      expect(h.remote.fetchCount('tasks'), 2, reason: '처음 한 번 + 끝난 뒤 한 번 더');
    });

    test('§8.1 신호가 행 값을 싣고 와도 로컬 DB 는 당겨오기 전까지 바뀌지 않고, 당겨온 결과가 비면 신호의 데이터는 로컬에 남지 않는다', () async {
      final injected = serverTask(id: 'from-signal', changedAt: '2026-11-10T09:00:01.000000+00:00', title: '신호에만 있는 제목');
      h.remote.emitSignal(data: injected);
      expect(await h.localTask('from-signal'), isNull, reason: '신호를 받은 순간에는 쓰지 않는다');

      h.scheduler.advance(ms(300));
      await h.engine.idle();
      expect(await h.localTask('from-signal'), isNull, reason: '서버(당겨오기) 결과에 없으면 로컬에도 없다');
      expect(await h.localTasks(), isEmpty);
    });

    test('§8.1 신호가 오면 서버에 생긴 행이 당겨오기로 로컬에 들어온다', () async {
      h.remote.addTask(serverTask(id: 'from-server', changedAt: '2026-11-10T09:00:02.000000+00:00', title: '다른 기기에서 추가'));
      h.remote.emitSignal();
      h.scheduler.advance(ms(300));
      await h.engine.idle();
      expect((await h.localTask('from-server'))!['title'], '다른 기기에서 추가');
    });
  });
}
