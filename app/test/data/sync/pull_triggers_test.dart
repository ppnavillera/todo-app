@TestOn('vm')
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_lifecycle.dart';

import '../../support/sync_harness.dart';

void main() {
  late SyncHarness h;

  setUp(() async {
    h = SyncHarness.create();
    await h.seedInbox();
  });

  tearDown(() => h.dispose());

  int pulls() => h.remote.fetchCount('tasks');

  group('00 §8.1 당겨오는 때', () {
    test('§8.1 앱 시작: 구독하고 한 번 당겨온다', () async {
      h.engine.start();
      await h.engine.idle();
      expect(pulls(), 1);
      expect(h.remote.isSubscribed, isTrue);
    });

    test('§8.1 탭이 다시 보임(앞으로 옴): hidden 이면 구독을 해제하고 돌아오면 재구독하며 한 번 당겨온다', () async {
      h.engine.start();
      await h.engine.idle();
      h.remote.fetches.clear();

      h.engine.setForeground(false);
      await h.engine.idle();
      expect(h.remote.isSubscribed, isFalse);
      expect(pulls(), 0, reason: '숨기는 것만으로는 당겨오지 않는다');

      h.engine.setForeground(true);
      await h.engine.idle();
      expect(h.remote.isSubscribed, isTrue);
      expect(h.remote.subscribeCount, 2);
      expect(pulls(), 1);
    });

    test('§8.1 Q31 (3) 생명주기 hidden·paused·detached 는 구독을 해제하고 resumed 는 재구독한다, inactive 만으로는 해제하지 않는다', () async {
      expect(foregroundForLifecycle(AppLifecycleState.resumed), isTrue);
      expect(foregroundForLifecycle(AppLifecycleState.hidden), isFalse);
      expect(foregroundForLifecycle(AppLifecycleState.paused), isFalse);
      expect(foregroundForLifecycle(AppLifecycleState.detached), isFalse);
      expect(foregroundForLifecycle(AppLifecycleState.inactive), isNull);

      h.engine.start();
      await h.engine.idle();
      final observer = SyncLifecycleObserver(h.engine);

      observer.didChangeAppLifecycleState(AppLifecycleState.inactive);
      await h.engine.idle();
      expect(h.remote.isSubscribed, isTrue, reason: '창이 포커스를 잃은 것만으로는 동기화를 멈추지 않는다');

      observer.didChangeAppLifecycleState(AppLifecycleState.hidden);
      expect(h.remote.isSubscribed, isFalse);
      observer.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await h.engine.idle();
      expect(h.remote.isSubscribed, isTrue);

      observer.didChangeAppLifecycleState(AppLifecycleState.paused);
      expect(h.remote.isSubscribed, isFalse);
      observer.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await h.engine.idle();
      expect(h.remote.isSubscribed, isTrue);
    });

    test('§8.1 숨겨진 동안 온 신호는 당겨오기를 일으키지 않고, 해제하면 모으던 창도 닫는다', () async {
      h.engine.start();
      await h.engine.idle();
      h.remote.fetches.clear();

      h.remote.emitSignal();
      h.engine.setForeground(false);
      h.scheduler.advance(const Duration(milliseconds: signalCollectMs));
      await h.engine.idle();
      expect(pulls(), 0);
    });

    test('§8.1 화면 진입: 한 번 당겨온다', () async {
      h.engine.screenEntered();
      await h.engine.idle();
      expect(pulls(), 1);
    });

    test('§8.1 실시간 신호: 모은 뒤 한 번 당겨온다', () async {
      h.engine.start();
      await h.engine.idle();
      h.remote.fetches.clear();
      h.remote.emitSignal();
      h.scheduler.advance(const Duration(milliseconds: signalCollectMs));
      await h.engine.idle();
      expect(pulls(), 1);
    });

    test('§8.1 Q31 (1) 구독이 (재)연결되면 한 번 당겨온다', () async {
      h.engine.start();
      await h.engine.idle();
      h.remote.fetches.clear();
      h.remote.connect();
      await h.engine.idle();
      expect(pulls(), 1);
    });

    test('§8.1 네트워크 복구: 한 번 당겨온다', () async {
      h.engine.networkRecovered();
      await h.engine.idle();
      expect(pulls(), 1);
    });

    test('§8.1 내 쓰기가 성공한 직후 한 번 당겨온다', () async {
      await h.engine.createTask('내 쓰기');
      await h.engine.idle();
      expect(h.remote.insertCalls, 1);
      expect(pulls(), 1);
    });

    test('§8.1 당겨오기가 실패하면 재시도 간격 뒤 다시 당겨온다', () async {
      h.remote.fetchErrorsByTable['tasks'] = [const RemoteException(status: 503, message: 'down')];
      h.engine.screenEntered();
      await h.engine.idle();
      expect(pulls(), 1);

      h.scheduler.advance(const Duration(milliseconds: syncRetryIntervalMs - 1));
      await h.engine.idle();
      expect(pulls(), 1);
      h.scheduler.advance(const Duration(milliseconds: 1));
      await h.engine.idle();
      expect(pulls(), 2);
    });

    test('§8.1 세션이 만료돼(401) 읽기가 거절되면 세션을 갱신하고 다시 읽는다', () async {
      h.remote.fetchErrorsByTable['tasks'] = [const RemoteException(status: 401, message: 'JWT expired')];
      h.engine.screenEntered();
      await h.engine.idle();
      expect(h.refresher.refreshCount, 1);
      expect(pulls(), 2, reason: '갱신 뒤 같은 읽기를 다시 한다');
    });
  });
}
