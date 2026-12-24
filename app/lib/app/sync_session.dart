import 'dart:async';

import '../core/clock/clock.dart';
import '../core/clock/scheduler.dart';
import '../core/rules/quick_add/draft.dart';
import '../data/local/local_store.dart';
import '../data/sync/sync_engine.dart';
import '../data/sync/sync_lifecycle.dart';
import '../platform/background_sync/background_sync_api.dart';
import '../platform/files/file_picker_port.dart';
import '../platform/links/link_opener_port.dart';

/// 로그인한 사용자 한 명의 로컬 DB·동기화 엔진 묶음. 로그아웃되거나 다른 사용자로 바뀌면 닫는다 (Q32).
class SyncSession {
  SyncSession({
    required this.userId,
    required this.store,
    required this.engine,
    this.networkRecovery,
    this.backgroundSync,
    this.filePicker,
    this.linkOpener,
    this.clock = const SystemClock(),
    this.scheduler = const SystemScheduler(),
  });

  final String userId;
  final LocalStore store;
  final SyncEngine engine;

  /// 네트워크 복구 알림 (웹 `online` 이벤트, 안드로이드 연결 상태의 「연결 없음 → 연결됨」과 연결된 채 연결 종류가 바뀜(`lib/platform/connectivity/`), Q68·Q75). 없으면 재시도 타이머만 쓴다.
  final Stream<void>? networkRecovery;

  /// 안드로이드 주기 동기화(백그라운드) 등록·본체 세션 응답 (00 §8.1 「주기 작업」, Q65). 웹·테스트는 없다.
  final BackgroundSync? backgroundSync;

  /// 첨부 파일 고르기·첨부 열기 (플랫폼 포트, 4B-3). 없으면(일부 시험) 첨부 흐름은 파일을 읽지 못한 것으로 끝난다.
  final FilePickerPort? filePicker;
  final LinkOpenerPort? linkOpener;

  /// 화면이 「오늘」을 정할 때 쓰는 시계 (메뉴 개수). 테스트는 가짜 시계를 넣는다.
  final Clock clock;

  /// 화면이 지연 뒤 할 일(상세의 자동 저장 예약)을 맡기는 실행기. 테스트는 가짜 예약 실행기를 넣는다.
  final Scheduler scheduler;

  /// 빠른 추가 입력 보관 (앱이 켜져 있는 동안만, 한 사용자의 묶음에 딸린다: 로그아웃하면 사라진다, §5.7 [추정], H-i).
  final QuickAddDrafts quickAddDrafts = QuickAddDrafts();

  /// 상세를 닫으며 항목으로 더하지 못한 「항목 추가」 줄의 글 (할 일 ID → 글, 앱이 켜져 있는 동안만). 다시 열면 칸에 남아 있다 (S18·P3).
  final Map<String, String> checklistAddDrafts = {};

  late final SyncLifecycleObserver _lifecycle = SyncLifecycleObserver(
    engine,
    // 백그라운드 작업이 같은 DB 파일에 쓴 행을 앞으로 올 때 다시 읽는다 (Q71 (2)).
    onResumed: () => unawaited(store.notifyExternalChanges()),
  );
  StreamSubscription<void>? _recovery;
  bool _started = false;

  /// 앱 시작(로그인된 상태로 열림) — 구독·당겨오기·남은 대기열 전송을 시작하고 앱 생명주기를 엔진에 잇는다.
  void start() {
    if (_started) {
      return;
    }
    _started = true;
    _lifecycle.attach();
    _recovery = networkRecovery?.listen((_) => engine.networkRecovered());
    engine.start();
    unawaited(backgroundSync?.start());
  }

  Future<void> dispose() async {
    if (_started) {
      _lifecycle.detach();
    }
    await _recovery?.cancel();
    unawaited(backgroundSync?.stop());
    engine.dispose();
    await store.close();
  }
}
