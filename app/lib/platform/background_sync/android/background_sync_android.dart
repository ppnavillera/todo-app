import 'dart:async';
import 'dart:isolate';
import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:workmanager/workmanager.dart';

import '../../../core/clock/clock.dart';
import '../../../core/clock/scheduler.dart';
import '../../../data/local/drift_local_store.dart';
import '../../../data/local/local_store.dart';
import '../../../data/local/open_database.dart';
import '../../../data/remote/supabase_remote.dart';
import '../../../data/sync/background_pull.dart';
import '../../../data/sync/background_replan.dart';
import '../../../data/sync/session_link.dart';
import '../../../features/reminder/reminder_strings.dart' as str;
import '../../notifications/notifications.dart';
import '../background_sync_api.dart';
import '../periodic_registration.dart';
import 'session_storage_sdk.dart';

/// 안드로이드 주기 동기화 (00 §8.1 당겨오는 때 「주기 작업」, B-flutter §1 workmanager, Q65·Q69·Q70·Q76).
/// 규칙은 모두 순수 파일(`periodic_registration.dart`, `data/sync/session_link.dart`·`background_pull.dart`)에 있고
/// 여기는 플러그인·이름 표·포트·SDK 를 이어 붙일 뿐이다.

/// Supabase 연결 값. 별도 엔진은 본체의 값을 받을 길이 없으므로 같은 컴파일 값(`--dart-define-from-file`)을 다시 읽는다.
const String _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const String _supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

/// 본체가 세션 응답 포트를 올리는 이름 (`dart:ui` `IsolateNameServer`: 모든 isolate 가 공유하는 이름 표).
const String mainSessionPortName = 'sync-main-session';

BackgroundSync createBackgroundSync() => AndroidBackgroundSync();

class AndroidBackgroundSync
    with WidgetsBindingObserver
    implements BackgroundSync {
  AndroidBackgroundSync();

  final ReceivePort _port = ReceivePort();
  late final MainSessionRegistrar _registrar = MainSessionRegistrar(
    registry: const NameServerSessionRegistry(),
    port: _port.sendPort,
  );
  bool _started = false;

  GoTrueClient get _auth => Supabase.instance.client.auth;

  bool get _hasSession => _auth.currentSession != null;

  @override
  Future<void> start() async {
    if (_started) {
      return;
    }
    _started = true;
    try {
      _listen();
      _registrar.sync(hasSession: _hasSession);
      WidgetsBinding.instance.addObserver(this);
      await registerPeriodicPull(
        const _WorkmanagerPlugin(),
        hasSession: _hasSession,
      );
      await registerPeriodicRemind(
        const _WorkmanagerPlugin(),
        hasSession: _hasSession,
      );
    } on Object {
      // 등록이 안 돼도 앱은 계속 쓴다. 다음 시작에 다시 시도한다. 새 로그를 남기지 않는다(3C 계약 「공통 약속」: 표지 넷뿐).
    }
  }

  @override
  Future<void> stop() async {
    if (!_started) {
      return;
    }
    _started = false;
    WidgetsBinding.instance.removeObserver(this);
    // 다음 세션이 이미 다른 포트를 올렸을 수 있다: 이름이 아직 내 포트일 때만 지우고 내 포트를 닫는다.
    if (IsolateNameServer.lookupPortByName(mainSessionPortName) ==
        _port.sendPort) {
      IsolateNameServer.removePortNameMapping(mainSessionPortName);
    }
    _port.close();
  }

  @override
  Future<void> cancelPeriodic() => Future.wait([
    cancelPeriodicPull(const _WorkmanagerPlugin()),
    cancelPeriodicRemind(const _WorkmanagerPlugin()),
  ]);

  void _listen() {
    final responder = MainSessionResponder(
      current: () {
        final session = _auth.currentSession;
        return session == null ? null : _tokensOf(session);
      },
      refresh: () async {
        final fresh = (await _auth.refreshSession()).session;
        if (fresh == null) {
          throw StateError('갱신 응답에 세션이 없다');
        }
        return _tokensOf(fresh);
      },
      expiry: const SessionExpiry(
        clock: SystemClock(),
        marginSeconds: sdkSessionExpiryMarginSeconds,
      ),
      scheduler: const SystemScheduler(),
    );
    _port.listen((message) async {
      if (message is SendPort) {
        message.send(await responder.reply());
      }
    });
  }

  static SessionTokens _tokensOf(Session session) => SessionTokens(
    userId: session.user.id,
    accessToken: session.accessToken,
    expiresAtSeconds: session.expiresAt ?? 0,
  );

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _registrar.sync(hasSession: _hasSession);
      case AppLifecycleState.detached:
        _registrar.detach();
      case AppLifecycleState.inactive ||
          AppLifecycleState.hidden ||
          AppLifecycleState.paused:
        break;
    }
  }
}

/// `IsolateNameServer` 를 본체의 등록 표로 쓴다.
class NameServerSessionRegistry implements SessionPortRegistry {
  const NameServerSessionRegistry();

  @override
  bool register(Object port) => IsolateNameServer.registerPortWithName(
    port as SendPort,
    mainSessionPortName,
  );

  @override
  void remove() {
    IsolateNameServer.removePortNameMapping(mainSessionPortName);
  }
}

/// 백그라운드 쪽: 이름 표에서 본체 포트를 찾고 요청·응답은 원시 값(`SendPort`·`Map<String, String>`)만 주고받는다.
/// `lookup` 이 돌려주는 `SendPort` 끼리의 `==` 는 「같은 `ReceivePort` 를 가리키는가」다 (순수 부분이 이 비교로 이름 지우기를 가른다).
class NameServerSessionChannel implements MainSessionChannel {
  const NameServerSessionChannel();

  @override
  Object? lookup() => IsolateNameServer.lookupPortByName(mainSessionPortName);

  @override
  Future<Map<String, String>> request(
    Object port, {
    required Future<void> abandoned,
  }) async {
    final reply = ReceivePort();
    unawaited(abandoned.then((_) => reply.close()));
    (port as SendPort).send(reply.sendPort);
    final message = await reply.first;
    reply.close();
    return Map<String, String>.from(message as Map);
  }

  @override
  void remove() {
    IsolateNameServer.removePortNameMapping(mainSessionPortName);
  }
}

class _WorkmanagerPlugin implements PeriodicWorkPlugin {
  const _WorkmanagerPlugin();

  @override
  Future<void> initialize() =>
      Workmanager().initialize(backgroundCallbackDispatcher);

  @override
  Future<void> registerPeriodic({
    required String uniqueName,
    required String taskName,
    required Duration frequency,
    required Duration initialDelay,
    required PeriodicExistingPolicy existing,
    required bool requiresNetwork,
  }) => Workmanager().registerPeriodicTask(
    uniqueName,
    taskName,
    frequency: frequency,
    initialDelay: initialDelay,
    constraints: requiresNetwork
        ? Constraints(networkType: NetworkType.connected)
        : null,
    existingWorkPolicy: existing == PeriodicExistingPolicy.keep
        ? ExistingPeriodicWorkPolicy.keep
        : ExistingPeriodicWorkPolicy.update,
  );

  @override
  Future<void> cancelByUniqueName(String uniqueName) =>
      Workmanager().cancelByUniqueName(uniqueName);
}

/// WorkManager 가 작업 때마다(앱 프로세스 안의 둘째 엔진, 프로세스가 죽었으면 새로 띄워) 부르는 진입점.
/// 어느 결과든(`pulled`·`noSession`·`error`) 「성공」을 돌려준다 — 다음 주기가 재시도다 (Q76).
@pragma('vm:entry-point')
void backgroundCallbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    try {
      DartPluginRegistrant.ensureInitialized();
      if (taskName == periodicRemindTaskName) {
        await _runPeriodicRemind();
      } else {
        await _runPeriodicPull();
      }
    } on Object {
      // 어떤 오류도 밖으로 내지 않는다.
    }
    return true;
  });
}

/// 저장소 세션. 읽기만 하면 토큰을 갱신하지 않는다.
SdkSessionStorage _sessionStorage() => SdkSessionStorage(
  storage: SharedPreferencesLocalStorage(
    persistSessionKey: sdkSessionStorageKey(_supabaseUrl),
  ),
  newAuth: () =>
      newRefreshOnlyAuth(supabaseUrl: _supabaseUrl, anonKey: _supabaseAnonKey),
);

Future<String?> _storedUserId() async =>
    (await _sessionStorage().read())?.tokens.userId;

Future<LocalStore> _openStore(String userId) async =>
    DriftLocalStore(openAppDatabase(userId), scheduler: const SystemScheduler());

/// 알림 맞추기 (5C). 알림이 없는 플랫폼이면 아무것도 하지 않는다.
Future<void> _replan(LocalStore store, String userId) async {
  final notifier = createReminderNotifier();
  if (notifier == null) {
    return;
  }
  await replanReminders(
    store: store,
    userId: userId,
    notifier: notifier,
    clock: const SystemClock(),
    currentUserId: _storedUserId,
    missedBody: str.missedReminderBody,
  );
}

/// 둘째 주기 작업: 서버를 부르지 않는다.
Future<void> _runPeriodicRemind() => runPeriodicReplan(
  readUserId: _storedUserId,
  openStore: _openStore,
  replan: _replan,
);

Future<BackgroundPullResult> _runPeriodicPull() async {
  const clock = SystemClock();
  const scheduler = SystemScheduler();
  final source = BackgroundSessionSource(
    channel: const NameServerSessionChannel(),
    storage: _sessionStorage(),
    expiry: const SessionExpiry(
      clock: clock,
      marginSeconds: sdkSessionExpiryMarginSeconds,
    ),
    scheduler: scheduler,
    log: debugPrint,
  );
  SupabaseClient? client;
  try {
    return await runPeriodicPull(
      obtainSession: source.obtain,
      openStore: _openStore,
      replan: _replan,
      createRemote: (tokens) {
        // 이 클라이언트는 로그인 상태를 갖지 않는다: 받은 접근 토큰만 붙여 행을 읽는다. 구독하지 않는다.
        final created = client = SupabaseClient(
          _supabaseUrl,
          _supabaseAnonKey,
          accessToken: () async => tokens.accessToken,
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        );
        return SupabaseRemote(created);
      },
      clock: clock,
      scheduler: scheduler,
      log: debugPrint,
    );
  } finally {
    try {
      await client?.dispose();
    } on Object {
      // 닫다 난 오류는 결과를 바꾸지 않는다.
    }
  }
}
