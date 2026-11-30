@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';

import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 00 §8.1 구독 신호 — 가입 응답과 서버의 postgres 변경 구독 확인 사이의 틈 (3B 검수 1회차 필수 수정 1, sync-contract S1).
///
/// 서버는 가입 응답(`subscribed`) 뒤에 변경 구독을 따로 준비하고 `system` 메시지로 확인한다. 그 사이에 커밋된 변경은
/// 신호가 오지 않는다. 가짜 원격의 [FakeRemote.connect] 가 가입 응답, [FakeRemote.ready] 가 그 확인이다.
/// 가짜 원격·가짜 시계로 실제로 기다리지 않는다.
void main() {
  late SyncHarness h;

  setUp(() async {
    h = SyncHarness.create();
    await h.seedInbox();
  });

  tearDown(() => h.dispose());

  int pulls() => h.remote.fetchCount('tasks');

  /// 가입 응답 때의 당겨오기가 끝난 뒤, 신호 없이 서버에만 행이 생긴다(구독 확인 전의 커밋).
  Future<void> commitBeforeReady(String id) async {
    h.remote.addTask(
      serverTask(
        id: id,
        changedAt: '2026-11-10T09:30:00.000000+00:00',
        title: '틈에 생긴 글',
      ),
    );
    await h.engine.idle();
  }

  group('00 §8.1 구독 신호: 구독 확인(system) 때 한 번 더 당겨온다', () {
    test(
      '00 §8.1 처음 구독: 가입 응답 때 당겨온 뒤 확인 전에 서버에 생긴 행은 신호가 없어도 구독 확인 때 받는다',
      () async {
        h.engine.start();
        h.remote.connect();
        await h.engine.idle();
        await commitBeforeReady('gap-1');
        expect(
          await h.localTask('gap-1'),
          isNull,
          reason: '신호가 오지 않아 아직 모른다(틈)',
        );
        h.remote.fetches.clear();

        h.remote.ready();
        await h.engine.idle();

        expect(pulls(), 1, reason: '구독 확인 때 한 번 당겨온다');
        expect((await h.localTask('gap-1'))?['title'], '틈에 생긴 글');
      },
    );

    test(
      '00 §8.1 다시 보임(재구독): 숨김 → 보임 뒤 가입 응답 때 당겨온 다음 확인 전에 생긴 행도 구독 확인 때 받는다',
      () async {
        h.engine.start();
        h.remote.connect();
        h.remote.ready();
        await h.engine.idle();

        h.engine.setForeground(false);
        await h.engine.idle();
        h.engine.setForeground(true);
        h.remote.connect();
        await h.engine.idle();
        expect(h.remote.subscribeCount, 2, reason: '새 구독');
        await commitBeforeReady('gap-2');
        expect(await h.localTask('gap-2'), isNull);

        h.remote.ready();
        await h.engine.idle();

        expect((await h.localTask('gap-2'))?['title'], '틈에 생긴 글');
      },
    );

    test(
      '00 §8.1 당겨오는 도중(tasks 를 읽은 뒤)에 행이 생기고 구독 확인이 오면, 그 당겨오기가 끝난 뒤 한 번 더 당겨와 받는다',
      () async {
        h.engine.start();
        await h.engine.idle();
        h.remote.fetches.clear();
        var fired = false;
        h.remote.onFetch = (table) {
          // tasks 다음 테이블을 읽기 시작할 때: 이번 당겨오기는 tasks 를 이미 읽었다.
          if (table == 'checklist_items' && !fired) {
            fired = true;
            h.remote.addTask(
              serverTask(
                id: 'gap-3',
                changedAt: '2026-11-10T09:30:00.000000+00:00',
                title: '도중에 생긴 글',
              ),
            );
            h.remote.ready();
          }
        };

        h.remote.connect();
        await h.engine.idle();

        expect(fired, isTrue);
        expect(pulls(), 2, reason: '가입 응답 때 1번 + 확인이 도중에 와서 끝난 뒤 1번');
        expect((await h.localTask('gap-3'))?['title'], '도중에 생긴 글');
      },
    );

    test(
      '00 §8.1 구독 확인이 없으면 틈에 생긴 행은 다음 계기 전까지 받지 못한다(고치기 전 동작의 대조)',
      () async {
        h.engine.start();
        h.remote.connect();
        await h.engine.idle();
        await commitBeforeReady('gap-4');
        h.scheduler.advance(const Duration(minutes: 5));
        await h.engine.idle();
        expect(await h.localTask('gap-4'), isNull);
      },
    );

    test('00 §8.1 엔진을 닫은 뒤 늦게 온 구독 확인은 당겨오지 않는다', () async {
      h.engine.start();
      h.remote.connect();
      await h.engine.idle();
      final lateReady = h.remote.readyCallback!;
      h.engine.dispose();
      h.remote.fetches.clear();

      lateReady();
      await h.engine.idle();

      expect(pulls(), 0);
    });
  });
}
