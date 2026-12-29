/// 백그라운드 주기 작업과 앱 본체 사이의 세션 경합 완화 — 순수 Dart (Q70, 3C 계약 「세션 경합 완화 방식」).
///
/// 같은 갱신 토큰을 본체(메모리 세션)와 별도 엔진(저장소 세션)이 따로 쓰면 서버가 앞 것을 폐기해 세션이 깨진다.
/// 그래서 **갱신하는 쪽을 하나로 둔다**:
/// - 본체가 살아 있으면(이름 표에 포트가 있음): 본체가 만료일 때 한 번 갱신하고 접근 토큰을 돌려준다([MainSessionResponder]).
///   백그라운드는 [BackgroundSessionSource] 로 그 토큰만 받아 쓰고 저장소를 읽거나 갱신하지 않는다.
/// - 본체가 없으면(프로세스가 죽어 새로 뜸): 백그라운드가 저장소 세션을 읽어 만료일 때만 정확히 한 번 갱신하고 같은 저장소에 쓴다.
///
/// 이 파일은 파일·UI·isolate 라이브러리와 플러그인·drift·Supabase 를 가져오지 않는다. 이름 표·포트·저장소·갱신은
/// 인터페이스로 받고(안드로이드 구현은 `lib/platform/background_sync/android/`), 시각은 주입한 [Clock]·[Scheduler] 로만 잰다.
/// 별도 엔진은 다른 isolate 그룹이라 본체와 주고받는 값은 원시 값(`String`·`int`·`Map<String, String>`·`SendPort`)뿐이다.
library;

import 'dart:async';

import '../../core/clock/clock.dart';
import '../../core/clock/scheduler.dart';
import '../../core/rules/policies/policies.dart';
import 'periodic_markers.dart';

/// 접근 토큰이 만료인가의 **단 하나의 판정** (3C 계약 D1·W1). 지금 + [marginSeconds] 가 `exp` 보다 **뒤일 때**만 만료다
/// (남은 시간 < 여유). SDK `Session.isExpired` 와 같은 경계다: 여유 30초일 때 30초 남음 → 만료 아님, 29초 남음 → 만료.
/// 여유 값은 상수로 적지 않고 받는다 (출처는 `lib/platform/background_sync/android/session_storage_sdk.dart`).
class SessionExpiry {
  const SessionExpiry({required this.clock, required this.marginSeconds});

  final Clock clock;
  final int marginSeconds;

  bool isExpired(int expiresAtSeconds) =>
      clock.now().millisecondsSinceEpoch + marginSeconds * 1000 >
      expiresAtSeconds * 1000;
}

/// 사용자 ID 와 접근 토큰. [expiresAtSeconds] 는 접근 토큰의 `exp`(에포크 초)다.
class SessionTokens {
  const SessionTokens({
    required this.userId,
    required this.accessToken,
    required this.expiresAtSeconds,
  });

  final String userId;
  final String accessToken;
  final int expiresAtSeconds;
}

/// 저장소에서 읽은 세션. 갱신 토큰은 갱신 구현만 쓴다.
class StoredSession {
  const StoredSession({required this.tokens, required this.refreshToken});

  final SessionTokens tokens;
  final String refreshToken;
}

/// 본체 응답의 `status` 값. 응답은 `Map<String, String>` 이다 (다른 isolate 그룹으로 보낼 수 있는 원시 값만).
const String sessionStatusOk = 'ok';
const String sessionStatusNone = 'noSession';
const String sessionStatusError = 'error';

const String _statusKey = 'status';
const String _userIdKey = 'userId';
const String _accessTokenKey = 'accessToken';

/// 앱 본체 쪽 응답 (본체가 살아 있을 때). 현재 세션의 접근 토큰이 만료일 때만 갱신을 **한 번** 부른다.
/// - 세션 없음 → `noSession`. 갱신이 실패하면(네트워크·서버) 세션을 지우지 않고 `error`.
/// - 갱신이 [refreshTimeout] 안에 안 끝나면 `error` 로 답한다(기다림 상한, 3C 평가자 N1). 이미 나간 SDK 요청은 취소되지
///   않아 늦게 끝나면 SDK 가 세션을 저장한다 — 본체 메모리와 저장소가 같은 클라이언트의 일이라 어긋나지 않는다.
class MainSessionResponder {
  MainSessionResponder({
    required this.current,
    required this.refresh,
    required this.expiry,
    required this.scheduler,
    this.refreshTimeout = const Duration(milliseconds: remoteRequestTimeoutMs),
  });

  /// 본체의 현재 세션 (없으면 null).
  final SessionTokens? Function() current;

  /// 본체 클라이언트로 갱신한다(저장은 SDK 가 한다). 실패하면 예외를 던진다.
  final Future<SessionTokens> Function() refresh;
  final SessionExpiry expiry;
  final Scheduler scheduler;
  final Duration refreshTimeout;

  Future<Map<String, String>> reply() async {
    SessionTokens? session;
    try {
      session = current();
      if (session == null) {
        return const {_statusKey: sessionStatusNone};
      }
      if (!expiry.isExpired(session.expiresAtSeconds)) {
        return _ok(session);
      }
      return _ok(
        await boundedWait(
          refresh(),
          scheduler: scheduler,
          timeout: refreshTimeout,
        ),
      );
    } on Object {
      // 사용자 ID 는 알려 준다: 갱신에 실패해도 그 사람의 알림은 다시 맞춘다 (5C, X4).
      return {
        _statusKey: sessionStatusError,
        if (session != null) _userIdKey: session.userId,
      };
    }
  }

  static Map<String, String> _ok(SessionTokens tokens) => {
    _statusKey: sessionStatusOk,
    _userIdKey: tokens.userId,
    _accessTokenKey: tokens.accessToken,
  };
}

/// [boundedWait] 가 시간 상한을 넘겼을 때.
class WaitTimeout implements Exception {
  const WaitTimeout();

  @override
  String toString() => 'WaitTimeout';
}

/// [call] 을 [timeout] 까지만 기다린다. 넘으면 [WaitTimeout] 을 던진다 (`Future.timeout` 대신 주입한 [Scheduler] 로 잰다).
/// 넘은 뒤에 끝나는 [call] 의 결과·오류는 버린다(잡히지 않는 예외로 번지지 않게).
Future<T> boundedWait<T>(
  Future<T> call, {
  required Scheduler scheduler,
  required Duration timeout,
}) {
  final done = Completer<T>();
  final timer = scheduler.after(timeout, () {
    if (!done.isCompleted) {
      done.completeError(const WaitTimeout());
    }
  });
  unawaited(
    call.then(
      (value) {
        timer.cancel();
        if (!done.isCompleted) {
          done.complete(value);
        }
      },
      onError: (Object error, StackTrace stack) {
        timer.cancel();
        if (!done.isCompleted) {
          done.completeError(error, stack);
        }
      },
    ),
  );
  return done.future;
}

/// 백그라운드 쪽에서 본체에 말을 거는 길 (이름 표 + 포트). 안드로이드 구현은 isolate 이름 표와 `SendPort` 를 쓴다.
abstract interface class MainSessionChannel {
  /// 이름 표에서 본체의 포트를 찾는다. 없으면 null. **이 값끼리 `==` 로 같은 포트인지 비교한다**
  /// (`SendPort` 의 `==` 는 「같은 `ReceivePort` 를 가리키는가」다).
  Object? lookup();

  /// 본체에 요청을 보내고 응답(`status`·`userId`·`accessToken`)을 기다린다. 응답이 영영 안 올 수 있다 —
  /// 호출한 쪽이 시간 상한을 걸고, 포기하면 [abandoned] 를 끝낸다(받는 포트를 닫을 수 있게).
  Future<Map<String, String>> request(
    Object port, {
    required Future<void> abandoned,
  });

  /// 이름 표의 이 이름을 지운다.
  void remove();
}

/// 「본체 없음」 경로의 저장소 세션 구현 (SDK 연결, `lib/platform/background_sync/android/session_storage_sdk.dart`).
abstract interface class SessionStorage {
  /// 저장소의 세션. 없거나 읽을 수 없으면 null. 만료를 판정하지 않는다 (판정은 [SessionExpiry] 한 곳).
  Future<StoredSession?> read();

  /// 갱신 요청을 **한 번** 보내고 성공하면 같은 저장소에 새 세션을 쓴 뒤 새 토큰을 돌려준다.
  /// 실패하면 예외를 던지고 저장소 세션은 그대로다.
  Future<SessionTokens> refreshAndSave(StoredSession session);
}

enum SessionOutcomeKind { granted, noSession, error }

/// [BackgroundSessionSource.obtain] 의 결과.
class SessionOutcome {
  const SessionOutcome._(this.kind, this.tokens, [this.userId]);

  const SessionOutcome.granted(SessionTokens tokens)
    : this._(SessionOutcomeKind.granted, tokens);

  /// 토큰은 못 얻었지만 누구의 세션인지는 안다(갱신 실패).
  const SessionOutcome.failed(String? userId)
    : this._(SessionOutcomeKind.error, null, userId);

  static const SessionOutcome noSession = SessionOutcome._(
    SessionOutcomeKind.noSession,
    null,
  );
  static const SessionOutcome error = SessionOutcome._(
    SessionOutcomeKind.error,
    null,
  );

  final SessionOutcomeKind kind;
  final SessionTokens? tokens;

  /// [SessionOutcomeKind.error] 일 때 알면 그 사용자.
  final String? userId;
}

/// 백그라운드 작업의 세션 얻기. 어느 경로인지 `[sync-periodic-pull] session main|storage` 로 남긴다 (값 없음).
class BackgroundSessionSource {
  BackgroundSessionSource({
    required this.channel,
    required this.storage,
    required this.expiry,
    required this.scheduler,
    required this.log,
    this.requestTimeout = const Duration(milliseconds: remoteRequestTimeoutMs),
  });

  final MainSessionChannel channel;
  final SessionStorage storage;
  final SessionExpiry expiry;
  final Scheduler scheduler;
  final void Function(String line) log;

  /// 본체 응답을 기다리는 상한 (기존 `remoteRequestTimeoutMs`, 새 상수 없음).
  final Duration requestTimeout;

  Future<SessionOutcome> obtain() async {
    try {
      final port = channel.lookup();
      return port == null ? await _fromStorage() : await _fromMain(port);
    } on Object {
      return SessionOutcome.error;
    }
  }

  Future<SessionOutcome> _fromMain(Object port) async {
    final abandoned = Completer<void>();
    Map<String, String> answer;
    try {
      answer = await boundedWait(
        channel.request(port, abandoned: abandoned.future),
        scheduler: scheduler,
        timeout: requestTimeout,
      );
    } on WaitTimeout {
      abandoned.complete();
      // 응답이 없다: 이 실행은 갱신도 당겨오기도 하지 않는다. 이름은 **찾은 포트가 지금 표의 포트와 같을 때만** 지운다
      // (그 사이 본체가 다시 등록했으면 새 것을 지우지 않는다, 3C 평가자 R1).
      if (channel.lookup() == port) {
        channel.remove();
      }
      return SessionOutcome.error;
    }
    final marker = '$periodicPullTag session main';
    log(marker);
    switch (answer['status']) {
      case sessionStatusOk:
        final userId = answer[_userIdKey];
        final accessToken = answer[_accessTokenKey];
        if (userId == null || accessToken == null) {
          return SessionOutcome.error;
        }
        // 접근 토큰만 쓴다. 만료 시각은 쓰지 않으므로 0 이다.
        return SessionOutcome.granted(
          SessionTokens(
            userId: userId,
            accessToken: accessToken,
            expiresAtSeconds: 0,
          ),
        );
      case sessionStatusNone:
        return SessionOutcome.noSession;
      default:
        return SessionOutcome.failed(answer[_userIdKey]);
    }
  }

  Future<SessionOutcome> _fromStorage() async {
    final marker = '$periodicPullTag session storage';
    log(marker);
    final stored = await storage.read();
    if (stored == null) {
      return SessionOutcome.noSession;
    }
    if (!expiry.isExpired(stored.tokens.expiresAtSeconds)) {
      return SessionOutcome.granted(stored.tokens);
    }
    // 정확히 한 번만 시도한다. 실패(네트워크·서버 거절)면 저장소 세션을 그대로 두고 error 다.
    try {
      final refreshed = await boundedWait(
        storage.refreshAndSave(stored),
        scheduler: scheduler,
        timeout: requestTimeout,
      );
      return SessionOutcome.granted(refreshed);
    } on Object {
      return SessionOutcome.failed(stored.tokens.userId);
    }
  }
}

/// 본체의 응답 포트를 이름 표에 올리고 내리는 쪽의 표 (안드로이드: isolate 이름 표).
abstract interface class SessionPortRegistry {
  /// 이름이 이미 있으면 false.
  bool register(Object port);

  void remove();
}

/// 본체의 등록 규칙: 세션이 있을 때만 등록하고, 같은 이름이 둘이 되지 않게 먼저 지운 뒤 등록한다(멱등).
/// `resumed` 마다 다시 부르고 `detached` 에서 지운다.
class MainSessionRegistrar {
  MainSessionRegistrar({required this.registry, required this.port});

  final SessionPortRegistry registry;
  final Object port;

  /// 세션이 생겼거나(또는 앱이 다시 앞으로 왔을 때) 부른다. 세션이 없으면 등록하지 않고 남은 이름도 지운다.
  void sync({required bool hasSession}) {
    registry.remove();
    if (hasSession) {
      registry.register(port);
    }
  }

  /// 앱이 끝날 때 (`detached`).
  void detach() => registry.remove();
}
