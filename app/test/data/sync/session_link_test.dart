// 이 파일은 VM 과 Chrome 둘 다에서 돈다 (순수 Dart: drift·dart:io·플러그인을 가져오지 않는다).
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/core/clock/scheduler.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/sync/session_link.dart';

/// 별도 엔진(백그라운드)과 앱 본체 사이의 세션 경합 완화 (00 §6, Q70, 3C 계약 B12 (가)~(마)).
/// 가짜 포트·가짜 저장소·가짜 시계, 실제로 기다리지 않는다. 만료 여유는 SDK 값(30초)을 주입한다 — 이 파일에서만 숫자로 적는다.
const int _margin = 30;
const _timeout = Duration(milliseconds: remoteRequestTimeoutMs);

final DateTime _t0 = DateTime.utc(2026, 12, 4, 10);
int get _t0Seconds => _t0.millisecondsSinceEpoch ~/ 1000;

SessionTokens _tokens(String access, {required int secondsLeft}) =>
    SessionTokens(userId: 'user-a', accessToken: access, expiresAtSeconds: _t0Seconds + secondsLeft);

/// 가짜 본체 세션: 메모리 세션 + 갱신 횟수. 갱신 토큰은 저장소와 같은 값을 쓴다.
class _FakeMainSession {
  _FakeMainSession(this.session);

  SessionTokens? session;
  int refreshCalls = 0;
  Object? refreshError;
  Completer<void>? refreshGate;
  String refreshToken = 'refresh-1';

  Future<SessionTokens> refresh() async {
    refreshCalls++;
    final gate = refreshGate;
    if (gate != null) {
      await gate.future;
    }
    final error = refreshError;
    if (error != null) {
      throw error;
    }
    refreshToken = 'refresh-2';
    return session = _tokens('access-new', secondsLeft: 3600);
  }
}

class _FakeStorage implements SessionStorage {
  _FakeStorage(this.stored);

  StoredSession? stored;
  int reads = 0;
  int refreshCalls = 0;
  int writes = 0;
  int removals = 0;
  Object? refreshError;

  @override
  Future<StoredSession?> read() async {
    reads++;
    return stored;
  }

  @override
  Future<SessionTokens> refreshAndSave(StoredSession session) async {
    refreshCalls++;
    final error = refreshError;
    if (error != null) {
      throw error;
    }
    writes++;
    final fresh = _tokens('access-storage-new', secondsLeft: 3600);
    stored = StoredSession(tokens: fresh, refreshToken: 'refresh-storage-2');
    return fresh;
  }
}

/// 가짜 이름 표: [port] 가 지금 표에 있는 포트다. 같은 포트인지는 `==` 로 비교된다 (SendPort 처럼).
class _FakeChannel implements MainSessionChannel {
  Object? port;
  Object? afterTimeoutPort; // 응답 대기 중 본체가 다시 등록한 새 포트 (null 이면 그대로)
  bool replyNever = false;
  Map<String, String> replyWith = const {};
  int requests = 0;
  int removals = 0;
  int abandonments = 0;
  bool _waiting = false;

  @override
  Object? lookup() {
    if (_waiting && afterTimeoutPort != null) {
      return afterTimeoutPort;
    }
    return port;
  }

  @override
  Future<Map<String, String>> request(Object port, {required Future<void> abandoned}) {
    requests++;
    unawaited(abandoned.then((_) => abandonments++));
    if (replyNever) {
      _waiting = true;
      return Completer<Map<String, String>>().future;
    }
    return Future.value(replyWith);
  }

  @override
  void remove() {
    removals++;
    port = null;
  }
}

class _Rig {
  _Rig() {
    clock = FakeClock(_t0);
    scheduler = FakeScheduler(clock);
    expiry = SessionExpiry(clock: clock, marginSeconds: _margin);
  }

  late final FakeClock clock;
  late final FakeScheduler scheduler;
  late final SessionExpiry expiry;
  final channel = _FakeChannel();
  final storage = _FakeStorage(null);
  final logs = <String>[];

  BackgroundSessionSource source() => BackgroundSessionSource(
        channel: channel,
        storage: storage,
        expiry: expiry,
        scheduler: scheduler,
        log: logs.add,
      );

  MainSessionResponder responder(_FakeMainSession main) =>
      MainSessionResponder(current: () => main.session, refresh: main.refresh, expiry: expiry, scheduler: scheduler);
}

void main() {
  group('§6 Q70 만료 판정은 한 곳 (SessionExpiry) — SDK isExpired 와 같은 경계', () {
    test('§6 경계: 30초 남음 → 만료 아님, 29초 남음 → 만료, 지났으면 만료', () {
      final rig = _Rig();
      expect(rig.expiry.isExpired(_t0Seconds + 30), isFalse);
      expect(rig.expiry.isExpired(_t0Seconds + 29), isTrue);
      expect(rig.expiry.isExpired(_t0Seconds - 1), isTrue);
      expect(rig.expiry.isExpired(_t0Seconds + 3600), isFalse);
    });

    test('§6 시계를 앞으로 돌리면 판정이 바뀐다 (주입한 Clock 만 본다)', () {
      final rig = _Rig();
      expect(rig.expiry.isExpired(_t0Seconds + 60), isFalse);
      rig.clock.advance(const Duration(seconds: 31));
      expect(rig.expiry.isExpired(_t0Seconds + 60), isTrue);
    });
  });

  group('§6 Q70 B12 (가) 본체 쪽 응답 (MainSessionResponder)', () {
    test('§6 세션 없음 → noSession, 갱신 0', () async {
      final rig = _Rig();
      final main = _FakeMainSession(null);
      final reply = await rig.responder(main).reply();
      expect(reply['status'], sessionStatusNone);
      expect(main.refreshCalls, 0);
    });

    test('§6 경계: 30초 남음 → 갱신 0, 지금 접근 토큰·사용자 ID 를 돌려준다', () async {
      final rig = _Rig();
      final main = _FakeMainSession(_tokens('access-now', secondsLeft: 30));
      final reply = await rig.responder(main).reply();
      expect(reply, {'status': sessionStatusOk, 'userId': 'user-a', 'accessToken': 'access-now'});
      expect(main.refreshCalls, 0);
    });

    test('§6 경계: 29초 남음 → 본체 갱신 정확히 1, 새 접근 토큰을 돌려준다', () async {
      final rig = _Rig();
      final main = _FakeMainSession(_tokens('access-old', secondsLeft: 29));
      final reply = await rig.responder(main).reply();
      expect(reply['status'], sessionStatusOk);
      expect(reply['accessToken'], 'access-new');
      expect(main.refreshCalls, 1);
    });

    test('§6 갱신이 네트워크 오류로 실패 → error, 세션을 지우지 않는다 (본체 세션 그대로)', () async {
      final rig = _Rig();
      final main = _FakeMainSession(_tokens('access-old', secondsLeft: -5))..refreshError = Exception('network');
      final reply = await rig.responder(main).reply();
      expect(reply['status'], sessionStatusError);
      expect(reply['userId'], 'user-a'); // 5C X4: 누구의 알림을 맞출지는 알려 준다
      expect(reply.containsKey('accessToken'), isFalse);
      expect(main.refreshCalls, 1);
      expect(main.session, isNotNull);
      expect(main.session!.accessToken, 'access-old');
    });

    test('§6 N1 갱신이 remoteRequestTimeoutMs 안에 안 끝나면 → error (기다림 상한), 늦은 끝은 버려진다', () async {
      final rig = _Rig();
      final main = _FakeMainSession(_tokens('access-old', secondsLeft: -5))..refreshGate = Completer<void>();
      Map<String, String>? reply;
      unawaited(rig.responder(main).reply().then((value) => reply = value));
      await pumpEventQueue();
      expect(reply, isNull);
      rig.scheduler.advance(_timeout - const Duration(milliseconds: 1));
      await pumpEventQueue();
      expect(reply, isNull);
      rig.scheduler.advance(const Duration(milliseconds: 1));
      await pumpEventQueue();
      expect(reply!['status'], sessionStatusError);
      main.refreshGate!.complete(); // 늦게 끝나도 잡히지 않는 예외가 없다
      await pumpEventQueue();
    });
  });

  group('§6 Q70 B12 (가)(마) 본체 있음: 백그라운드는 저장소를 건드리지 않는다', () {
    test('§6 응답 ok → 갱신 0·저장소 읽기 0·저장소 쓰기 0, 응답의 토큰·사용자 ID 로만 진행, 표지 session main 하나', () async {
      final rig = _Rig();
      rig.channel
        ..port = 'port-1'
        ..replyWith = {'status': sessionStatusOk, 'userId': 'user-a', 'accessToken': 'access-main'};
      final outcome = await rig.source().obtain();
      expect(outcome.kind, SessionOutcomeKind.granted);
      expect(outcome.tokens!.userId, 'user-a');
      expect(outcome.tokens!.accessToken, 'access-main');
      expect(rig.storage.reads, 0);
      expect(rig.storage.refreshCalls, 0);
      expect(rig.storage.writes, 0);
      expect(rig.logs, ['[sync-periodic-pull] session main']);
    });

    test('§6 (마) 백그라운드 한 번 뒤에도 본체 메모리의 갱신 토큰 == 저장소의 갱신 토큰', () async {
      final rig = _Rig();
      final main = _FakeMainSession(_tokens('access-main', secondsLeft: 3000));
      rig.storage.stored = StoredSession(tokens: _tokens('access-main', secondsLeft: 3000), refreshToken: main.refreshToken);
      rig.channel
        ..port = 'port-1'
        ..replyWith = await rig.responder(main).reply();
      await rig.source().obtain();
      expect(rig.storage.stored!.refreshToken, main.refreshToken);
      expect(rig.storage.writes, 0);
    });

    test('§6 본체가 세션 없음으로 답 → noSession (저장소를 읽지 않는다)', () async {
      final rig = _Rig();
      rig.channel
        ..port = 'port-1'
        ..replyWith = const {'status': sessionStatusNone};
      expect((await rig.source().obtain()).kind, SessionOutcomeKind.noSession);
      expect(rig.storage.reads, 0);
    });

    test('§6 본체가 error 로 답 → error (갱신 0·저장소 읽기 0)', () async {
      final rig = _Rig();
      rig.channel
        ..port = 'port-1'
        ..replyWith = const {'status': sessionStatusError, 'userId': 'user-a'};
      final outcome = await rig.source().obtain();
      expect(outcome.kind, SessionOutcomeKind.error);
      expect(outcome.userId, 'user-a'); // 5C X4
      expect(rig.storage.reads, 0);
      expect(rig.storage.refreshCalls, 0);
    });
  });

  group('§6 Q70 B12 (다) 응답 없음', () {
    test('§6 remoteRequestTimeoutMs 가 지나면 → error, 갱신 0·당겨오기용 토큰 없음, 같은 포트면 이름 지우기 1', () async {
      final rig = _Rig();
      rig.channel
        ..port = 'port-1'
        ..replyNever = true;
      SessionOutcome? outcome;
      unawaited(rig.source().obtain().then((value) => outcome = value));
      await pumpEventQueue();
      expect(outcome, isNull);
      rig.scheduler.advance(_timeout - const Duration(milliseconds: 1));
      await pumpEventQueue();
      expect(outcome, isNull);
      rig.scheduler.advance(const Duration(milliseconds: 1));
      await pumpEventQueue();
      expect(outcome!.kind, SessionOutcomeKind.error);
      expect(outcome!.tokens, isNull);
      expect(rig.storage.reads, 0);
      expect(rig.storage.refreshCalls, 0);
      expect(rig.channel.removals, 1);
      expect(rig.channel.abandonments, 1);
      expect(rig.logs, isEmpty, reason: '응답이 없으면 어느 경로로 세션을 얻었다는 표지도 없다');
    });

    test('§6 R1 그 사이 본체가 다른 포트로 다시 등록했으면 → error 이지만 이름 지우기 0 (새 것을 지우지 않는다)', () async {
      final rig = _Rig();
      rig.channel
        ..port = 'port-1'
        ..afterTimeoutPort = 'port-2'
        ..replyNever = true;
      SessionOutcome? outcome;
      unawaited(rig.source().obtain().then((value) => outcome = value));
      await pumpEventQueue();
      rig.scheduler.advance(_timeout);
      await pumpEventQueue();
      expect(outcome!.kind, SessionOutcomeKind.error);
      expect(rig.channel.removals, 0);
    });
  });

  group('§6 Q70 B12 (나) 본체 없음: 저장소 세션을 읽어 만료일 때만 정확히 한 번 갱신', () {
    test('§6 이름 없음 + 저장소 세션 없음 → noSession, 갱신 0, 표지 session storage', () async {
      final rig = _Rig();
      expect((await rig.source().obtain()).kind, SessionOutcomeKind.noSession);
      expect(rig.storage.reads, 1);
      expect(rig.storage.refreshCalls, 0);
      expect(rig.logs, ['[sync-periodic-pull] session storage']);
    });

    test('§6 경계: 30초 남음 → 갱신 0, 저장된 접근 토큰으로 진행', () async {
      final rig = _Rig();
      rig.storage.stored = StoredSession(tokens: _tokens('access-stored', secondsLeft: 30), refreshToken: 'refresh-storage-1');
      final outcome = await rig.source().obtain();
      expect(outcome.kind, SessionOutcomeKind.granted);
      expect(outcome.tokens!.accessToken, 'access-stored');
      expect(rig.storage.refreshCalls, 0);
      expect(rig.storage.writes, 0);
    });

    test('§6 경계: 29초 남음 → 갱신 정확히 1, 같은 저장소에 새 세션 쓰기 1, 새 접근 토큰으로 진행', () async {
      final rig = _Rig();
      rig.storage.stored = StoredSession(tokens: _tokens('access-stored', secondsLeft: 29), refreshToken: 'refresh-storage-1');
      final outcome = await rig.source().obtain();
      expect(outcome.kind, SessionOutcomeKind.granted);
      expect(outcome.tokens!.accessToken, 'access-storage-new');
      expect(rig.storage.refreshCalls, 1);
      expect(rig.storage.writes, 1);
      expect(rig.storage.removals, 0);
    });

    test('§6 갱신이 네트워크 오류로 실패 → error, 저장소 세션 그대로, 갱신은 한 번만 시도', () async {
      final rig = _Rig();
      final before = StoredSession(tokens: _tokens('access-stored', secondsLeft: -100), refreshToken: 'refresh-storage-1');
      rig.storage
        ..stored = before
        ..refreshError = Exception('network');
      final outcome = await rig.source().obtain();
      expect(outcome.kind, SessionOutcomeKind.error);
      expect(outcome.userId, before.tokens.userId); // 5C X4
      expect(rig.storage.refreshCalls, 1);
      expect(rig.storage.writes, 0);
      expect(rig.storage.removals, 0);
      expect(identical(rig.storage.stored, before), isTrue);
    });

    test('§6 이름이 있으면 저장소 세션을 읽지도 갱신하지도 않는다 (이름 없음 경로와 갈린다)', () async {
      final rig = _Rig();
      rig.storage.stored = StoredSession(tokens: _tokens('access-stored', secondsLeft: -100), refreshToken: 'refresh-storage-1');
      rig.channel
        ..port = 'port-1'
        ..replyWith = {'status': sessionStatusOk, 'userId': 'user-a', 'accessToken': 'access-main'};
      await rig.source().obtain();
      expect(rig.storage.reads, 0);
      expect(rig.storage.refreshCalls, 0);
    });
  });

  group('§6 Q70 B12 (라) 본체의 등록 (MainSessionRegistrar)', () {
    test('§6 세션이 생기면 등록 1, resumed 마다 다시 불러도 이름은 하나, detached 에서 지움', () {
      final registry = _FakeRegistry();
      final registrar = MainSessionRegistrar(registry: registry, port: 'port-a');
      registrar.sync(hasSession: true);
      expect(registry.names, ['port-a']);
      registrar.sync(hasSession: true); // resumed
      registrar.sync(hasSession: true); // resumed
      expect(registry.names, ['port-a']);
      expect(registry.registerCalls, 3);
      expect(registry.removeCalls, 3, reason: '등록 전에 늘 먼저 지운다');
      registrar.detach();
      expect(registry.names, isEmpty);
    });

    test('§6 세션이 없으면 등록 0 (남은 이름도 지운다)', () {
      final registry = _FakeRegistry();
      final registrar = MainSessionRegistrar(registry: registry, port: 'port-a');
      registrar.sync(hasSession: false);
      expect(registry.registerCalls, 0);
      expect(registry.names, isEmpty);
      registrar.sync(hasSession: true);
      registrar.sync(hasSession: false); // 로그아웃
      expect(registry.names, isEmpty);
    });
  });
}

class _FakeRegistry implements SessionPortRegistry {
  final List<Object> names = [];
  int registerCalls = 0;
  int removeCalls = 0;

  @override
  bool register(Object port) {
    registerCalls++;
    if (names.isNotEmpty) {
      return false;
    }
    names.add(port);
    return true;
  }

  @override
  void remove() {
    removeCalls++;
    names.clear();
  }
}
