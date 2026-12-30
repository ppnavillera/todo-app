import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/clock/clock.dart';
import '../core/clock/scheduler.dart';
import '../data/local/drift_local_store.dart';
import '../data/local/open_database.dart';
import '../data/local/storage_mode.dart';
import '../data/remote/supabase_auth_service.dart';
import '../data/remote/supabase_remote.dart';
import '../data/sync/id_generator.dart';
import '../data/sync/sync_engine.dart';
import '../platform/auth_redirect/auth_redirect.dart';
import '../platform/background_sync/background_sync.dart';
import '../platform/connectivity/connectivity.dart';
import '../platform/files/files.dart';
import '../platform/links/links.dart';
import '../platform/notifications/notifications.dart';
import '../platform/run_presence/run_presence.dart';
import '../platform/send_lock/send_lock.dart';
import '../platform/time_zone/time_zone.dart';
import '../platform/typed_journal/typed_journal_storage.dart';
import 'app_services.dart';
import 'reminder_tap.dart';
import 'sync_session.dart';

/// 실제 서비스 연결: `Supabase.initialize` 가 끝난 뒤에 부른다.
/// [url]·[anonKey] 는 `Supabase.initialize` 에 넘긴 것과 같은 값이다(`--dart-define-from-file`, 로그에 남기지 않는다).
AppServices createProductionServices({
  required String url,
  required String anonKey,
}) {
  final client = Supabase.instance.client;
  final auth = SupabaseAuthService(
    client,
    redirectTo: resetPasswordRedirectUrl(),
  );
  // 로그인 전의 누름도 받아야 하므로 묶음 밖에 하나 둔다. 안드로이드도 웹도 아니면 null.
  final tapNotifier = createReminderNotifier();
  return AppServices(
    auth: auth,
    reminderTaps: tapNotifier == null
        ? null
        : (ReminderTapCenter(tapNotifier)..start()),
    openSession: (userId) {
      // 웹에서 브라우저가 영속 저장을 막으면 메모리 DB 로 내려간다 — 그 사실이 mode 로 들어온다 (ITEM-110).
      final mode = LocalStorageMode();
      final store = DriftLocalStore(
        openAppDatabase(userId, mode: mode),
        mode: mode,
      );
      // 웹: 치던 글의 임시 기록(Q176)과 삭제 확정의 동기 기록(6A D21)이 같은 페이지로 적는다.
      final journalStorage = createTypedJournalStorage();
      final engine = SyncEngine(
        userId: userId,
        // 행·RPC 요청은 자기 연결 묶음을 가진 REST 전용 클라이언트로 보낸다. 복구·시간 초과 때 새로 만든다 (Q74).
        // 접근 토큰은 로그인한 [client] 의 세션에서 읽는다(만료면 그쪽이 갱신한다). 이 클라이언트는 스스로 세션을 갖지 않는다.
        remote: SupabaseRemote(
          client,
          newRestClient: () => SupabaseClient(
            url,
            anonKey,
            accessToken: () async =>
                (await client.auth.getSession())?.accessToken,
            authOptions: const AuthClientOptions(autoRefreshToken: false),
          ),
        ),
        store: store,
        clock: const SystemClock(),
        scheduler: const SystemScheduler(),
        sessions: auth,
        newId: secureUuidGenerator(),
        runs: createRunPresence(), // 웹: 자동 저장을 친 탭이 켜져 있는가 (00 §8.3, Q179)
        sendLock: createSendLock(userId), // 웹: 탭 둘 중 한 탭만 대기열을 보낸다 (Q33)
        isOnline: networkIsOnline, // 첨부는 온라인에서만 올린다 (Q122 (1))
        deleteStorage: journalStorage,
      );
      return SyncSession(
        userId: userId,
        store: store,
        engine: engine,
        networkRecovery: networkRecoveryEvents(),
        journalStorage: journalStorage,
        filePicker: createFilePicker(),
        linkOpener: createLinkOpener(),
        readTimeZoneName: readDeviceTimeZoneName,
        reminderNotifier:
            createReminderNotifier(), // 안드로이드·웹 알림 (B-flutter §4.1)
        backgroundSync:
            createBackgroundSync(), // 안드로이드: 주기 당겨오기 작업 등록 + 본체 세션 응답 (Q65·Q70), 웹: 아무것도 안 함
      );
    },
  );
}
