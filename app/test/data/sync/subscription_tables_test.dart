@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/local/table_keys.dart';
import 'package:todo_app/data/remote/remote.dart';

import '../../support/sync_harness.dart';

/// 00 §8.1 당겨오는 때·실시간 구독을 새 테이블이 늘어난 상태에서 확인한다 (ITEM-111, A35).
void main() {
  late SyncHarness h;

  setUp(() async {
    h = SyncHarness.create();
    await h.seedInbox();
  });

  tearDown(() => h.dispose());

  int pulls() => h.remote.fetchCount('tasks');

  test('00 §8.1 구독하는 테이블은 서버 publication 에 있는 것 중 당겨오는 13개(plan_limits 제외, deletions 포함)이고 마이그레이션 목록과 같다', () {
    final sql = File('../supabase/migrations/20261109120003_rls_storage_realtime.sql').readAsStringSync();
    final block = RegExp(r'foreach t in array array\[(.*?)\] loop', dotAll: true).firstMatch(sql.substring(sql.indexOf('실시간')))!.group(1)!;
    final publication = RegExp(r"'(\w+)'").allMatches(block).map((m) => m.group(1)!).toSet();
    expect(publication.length, 14);
    expect(signalTables.toSet(), publication.difference({'profiles'}), reason: 'profiles 는 당겨오지 않는다 (Q59)');
    expect(signalTables.length, 13);
    expect(signalTables.contains('plan_limits'), isFalse, reason: 'plan_limits 는 신호가 없고 당겨오기로만 갱신된다 (Q59)');
    expect(signalTables.toSet().difference(pulledTables.toSet()), isEmpty);
    expect(File('lib/data/remote/supabase_remote.dart').readAsStringSync(), contains('for (final table in signalTables)'));
  });

  group('00 §8.1 당겨오는 때마다 14개 테이블을 모두 읽는다', () {
    /// 14개 테이블이 모두 같은 횟수만큼(최소 1번) 읽혔다. 시작·다시 보임은 대기열 전송이 성공한 뒤 한 번 더 당겨오므로 2번일 수 있다.
    Future<void> expectAllTablesPulledOnce(String reason) async {
      final counts = {for (final table in pulledTables) table: h.remote.fetchCount(table)};
      expect(counts.values.toSet().length, 1, reason: '$reason: 모든 테이블이 같은 횟수 $counts');
      expect(counts.values.first, greaterThanOrEqualTo(1), reason: reason);
    }

    setUp(() => h.remote.fetches.clear());

    test('(가) 시작: 구독 + 당겨오기 + 대기열 전송', () async {
      await h.engine.createTask('남은 글'); // 지난 실행에서 남은 대기열을 흉내 낸다
      await h.engine.idle();
      h.remote.fetches.clear();
      h.remote.insertErrors.add(const RemoteException.network());
      await h.engine.createTask('보류 글');
      await h.engine.idle();
      h.remote.fetches.clear();
      h.remote.callLog.clear();
      h.engine.start();
      await h.engine.idle();
      expect(h.remote.isSubscribed, isTrue);
      await expectAllTablesPulledOnce('시작');
      expect(h.remote.callLog.where((c) => c.startsWith('insert:')), isNotEmpty, reason: '대기열 전송');
    });

    test('(나) 숨김: 구독 해제, 이후 신호 무시 / (다) 다시 보임: 구독 + 당겨오기 + 대기열 전송', () async {
      h.engine.start();
      await h.engine.idle();
      h.remote.fetches.clear();
      h.engine.setForeground(false);
      await pumpEventQueue();
      expect(h.remote.isSubscribed, isFalse);
      h.remote.emitSignal();
      h.scheduler.advance(const Duration(milliseconds: signalCollectMs * 3));
      await h.engine.idle();
      expect(pulls(), 0, reason: '숨겨진 동안 신호는 당겨오기를 일으키지 않는다');

      h.remote.insertErrors.add(const RemoteException.network());
      await h.engine.createTask('숨김 중 쓴 글');
      await h.engine.idle();
      h.remote.callLog.clear();
      h.remote.fetches.clear();
      h.engine.setForeground(true);
      await h.engine.idle();
      expect(h.remote.isSubscribed, isTrue);
      await expectAllTablesPulledOnce('다시 보임');
      expect(h.remote.callLog.where((c) => c.startsWith('insert:')), isNotEmpty, reason: '다시 보이면 대기열 전송(force)');
    });

    test('(라) 화면 진입 당겨오기', () async {
      h.engine.screenEntered();
      await h.engine.idle();
      await expectAllTablesPulledOnce('화면 진입');
    });

    test('(마) 내 쓰기가 성공한 뒤 당겨오기', () async {
      await h.engine.createTask('내 쓰기');
      await h.engine.idle();
      await expectAllTablesPulledOnce('내 쓰기 뒤');
    });

    test('(바) 네트워크 복구 때 전송 + 당겨오기', () async {
      h.remote.insertErrors.add(const RemoteException.network());
      await h.engine.createTask('복구 전 글');
      await h.engine.idle();
      h.remote.fetches.clear();
      h.remote.callLog.clear();
      h.engine.networkRecovered();
      await h.engine.idle();
      expect(h.remote.callLog.where((c) => c.startsWith('insert:')), isNotEmpty);
      for (final table in pulledTables) {
        expect(h.remote.fetchCount(table), greaterThanOrEqualTo(1), reason: table);
      }
    });

    test('(사) 구독이 (재)연결되면 당겨오기 / 실시간 신호는 signalCollectMs 모은 뒤 한 번 당겨온다', () async {
      h.engine.start();
      await h.engine.idle();
      h.remote.fetches.clear();
      h.remote.connect();
      await h.engine.idle();
      await expectAllTablesPulledOnce('재연결');

      h.remote.fetches.clear();
      h.remote.emitSignal();
      h.remote.emitSignal();
      h.scheduler.advance(const Duration(milliseconds: signalCollectMs - 1));
      expect(pulls(), 0);
      h.scheduler.advance(const Duration(milliseconds: 1));
      await h.engine.idle();
      await expectAllTablesPulledOnce('신호');
    });
  });
}
