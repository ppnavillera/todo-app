import 'dart:async';

import '../core/clock/clock.dart';
import '../core/clock/scheduler.dart';
import '../core/rules/policies/policies.dart';
import '../core/rules/quick_add/draft.dart';
import '../data/local/local_store.dart';
import '../data/sync/sync_engine.dart';
import '../data/sync/sync_lifecycle.dart';
import '../data/sync/typed_journal.dart';
import '../data/sync/typed_replay.dart';
import '../platform/background_sync/background_sync_api.dart';
import '../platform/files/file_picker_port.dart';
import '../platform/links/link_opener_port.dart';
import '../platform/notifications/reminder_notifier.dart';
import 'app_pro.dart';
import 'app_time_zones.dart';
import 'draft_rows.dart';
import 'reminder_permissions.dart';
import 'reminder_scheduler.dart';
import 'task_actions.dart';
import 'unsaved_texts.dart';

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
    this.readTimeZoneName,
    this.reminderNotifier,
    this.clock = const SystemClock(),
    this.scheduler = const SystemScheduler(),
    JournalStorage? journalStorage,
  }) : journal = journalStorage == null
           ? null
           : TypedJournal(
               storage: journalStorage,
               userId: userId,
               enabled: () => store.isPersistent,
               clock: clock,
             );

  /// 치던 글의 임시 기록 (Q176, 웹만). 안드로이드·시험 기본값은 없다.
  final TypedJournal? journal;

  final String userId;
  final LocalStore store;
  final SyncEngine engine;

  /// 삭제 대기와 ↶ (6A D1).
  late final TaskActions actions = TaskActions(
    engine: engine,
    store: store,
    clock: clock,
    scheduler: scheduler,
    track: trackClosing,
  );

  /// 네트워크 복구 알림 (웹 `online` 이벤트, 안드로이드 연결 상태의 「연결 없음 → 연결됨」과 연결된 채 연결 종류가 바뀜(`lib/platform/connectivity/`), Q68·Q75). 없으면 재시도 타이머만 쓴다.
  final Stream<void>? networkRecovery;

  /// 안드로이드 주기 동기화(백그라운드) 등록·본체 세션 응답 (00 §8.1 「주기 작업」, Q65). 웹·테스트는 없다.
  final BackgroundSync? backgroundSync;

  /// 첨부 파일 고르기·첨부 열기 (플랫폼 포트, 4B-3). 없으면(일부 시험) 첨부 흐름은 파일을 읽지 못한 것으로 끝난다.
  final FilePickerPort? filePicker;
  final LinkOpenerPort? linkOpener;

  /// 기기의 IANA 시간대 이름 읽기 (플랫폼, 00 §8.4). 없으면(일부 시험) 읽기 실패와 같다.
  final Future<String?> Function()? readTimeZoneName;

  /// 기기 알림 (B-flutter §4.1). 대부분의 시험은 없다.
  final ReminderNotifier? reminderNotifier;

  /// 알림을 할 일에 맞춘다. 알림이 없는 곳에서는 null.
  late final ReminderScheduler? reminders = reminderNotifier == null
      ? null
      : ReminderScheduler(
          notifier: reminderNotifier!,
          store: store,
          userId: userId,
          clock: clock,
          scheduler: scheduler,
          timeZones: timeZones,
          hidden: actions.hiddenAmong,
          hiddenChanges: actions,
        );

  /// 알림을 저장한 뒤의 권한 요청·안내. 알림이 없는 곳에서는 null.
  late final ReminderPermissions? reminderPermissions = reminderNotifier == null
      ? null
      : ReminderPermissions(notifier: reminderNotifier!, store: store);

  final _reminderSaved = StreamController<void>.broadcast();

  /// 알림이 있는 일정을 저장했다. 화면이 듣고 권한을 묻는다.
  Stream<void> get reminderSaved => _reminderSaved.stream;

  void noteReminderSaved() {
    if (!_closed) {
      _reminderSaved.add(null);
    }
  }

  /// 앞 묶음이 다른 계정이었다: 그 계정의 예약과 떠 있는 알림을 지운다. `AuthGate` 가 [start] 전에 정한다.
  bool clearReminders = false;

  /// 화면이 「오늘」을 정할 때 쓰는 시계 (메뉴 개수). 테스트는 가짜 시계를 넣는다.
  final Clock clock;

  /// 앱 시간대와 「오늘」 (00 §8.4). 날짜를 저장하는 곳과 「오늘」을 정하는 곳은 여기서 읽는다.
  late final AppTimeZones timeZones = AppTimeZones(
    clock: clock,
    readName: readTimeZoneName,
  );

  /// Pro 사용 중인가 (로컬 `entitlements`). 「Pro 사용」 스위치와 「지속 시간」 잠금이 읽는다 (5A 계약 4.6).
  late final AppPro pro = AppPro(store);

  /// 화면이 지연 뒤 할 일(상세의 자동 저장 예약)을 맡기는 실행기. 테스트는 가짜 예약 실행기를 넣는다.
  final Scheduler scheduler;

  /// 아직 저장하지 않은 글 (빠른 추가·저장 단추가 있는 창·더하지 못한 「항목 추가」, 메모리). 같은 계정으로 다시 로그인하면 앞
  /// 묶음의 것을 넘겨받는다: `AuthGate` 가 [start] 전에 넣는다.
  UnsavedTexts unsaved = UnsavedTexts();

  /// 저장 전 글을 로컬 DB 에 적는 곳 (치던 글 기록이 없는 안드로이드에서만).
  late final DraftRows draftRows = DraftRows(
    store,
    enabled: journal == null,
    track: trackClosing,
  );

  /// 적어 둔 저장 전 글을 되살리지 않고 버린다: 그 사이 다른 계정이 들어왔다. `AuthGate` 가 [start] 전에 정한다.
  bool discardSavedDrafts = false;

  /// 적어 둔 저장 전 글을 [unsaved] 에 되살렸다.
  Future<void> get draftsLoaded => _draftsLoaded;
  Future<void> _draftsLoaded = Future<void>.value();

  /// 한도 때문에 「항목 추가」 글이 남은 할 일. 다음에 그 상세를 열 때 한 번 알리고 뺀다.
  final Set<String> restoredFull = {};

  /// 빠른 추가 입력 보관 (§5.7 [추정], H-i).
  QuickAddDrafts get quickAddDrafts => unsaved.quickAdd;

  /// 상세를 닫으며 항목으로 더하지 못한 「항목 추가」 줄의 글 (할 일 ID → 글). 다시 열면 칸에 남아 있다 (S18·P3).
  Map<String, String> get checklistAddDrafts => unsaved.checklistAdd;

  /// 저장 단추가 있는 창의 글 칸 [key].
  DraftSlot draft(String key) =>
      DraftSlot(unsaved.windows, key, ending: () => _ending);

  late final SyncLifecycleObserver _lifecycle = SyncLifecycleObserver(
    engine,
    // 백그라운드 작업이 같은 DB 파일에 쓴 행을 앞으로 올 때 다시 읽는다 (Q71 (2)). 그 사이 닫힌 다른 탭의 치던 글도 저장한다.
    onForeground: (foreground) => reminders?.setBackground(!foreground),
    onResumed: () {
      // 기기 시간대(00 §8.4)와 알림 권한이 바뀌었을 수 있다.
      unawaited(timeZones.refresh().then((_) => reminders?.request()));
      unawaited(store.notifyExternalChanges());
      unawaited(_restoreTyped());
    },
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
    // 당겨오기보다 먼저 읽는다: 큰 당겨오기의 트랜잭션 뒤에 서지 않게.
    quickAddDrafts
      ..save = draftRows.quick
      ..newId = engine.newTaskId;
    _draftsLoaded = () async {
      try {
        restoredFull.addAll(
          await draftRows.load(unsaved, discard: discardSavedDrafts),
        );
      } on Object {
        // 적어 둔 줄은 남아 있다: 다음에 다시 읽는다.
      }
    }();
    trackClosing(_draftsLoaded);
    _zoneRead = timeZones.refresh(); // 기다리지 않는다: 읽기 전의 「오늘」은 기기 시계의 달력이다
    trackClosing(_startEngine());
    pro.watch();
    unawaited(backgroundSync?.start());
    journal?.eraseOtherUsers();
    unawaited(_restoreTyped());
  }

  Future<void>? _zoneRead;
  final _restored = Completer<void>();

  /// 앞 실행의 삭제를 다시 넣었다. 그 전에는 지워질 할 일이 로컬에서 살아 있어 보인다.
  Future<void> get restored => _restored.future;

  void _startReminders() => reminders
    ?..clearFirst = clearReminders
    ..start(zoneReady: _zoneRead);

  /// 앞 실행이 확정하다 만 삭제를 먼저 다시 넣고 알림 맞추기와 동기화를 시작한다 (6A D21). 다시 넣기가 실패해도 시작한다: 기록은
  /// 남는다. 알림은 당겨오기보다 먼저 할 일을 읽는다(큰 당겨오기의 트랜잭션 뒤에 서지 않게).
  Future<void> _startEngine() async {
    try {
      await engine.replayDeletes(); // 첫 await 전에 불러야 화면의 당겨오기가 앞서지 않는다
    } on Object {
      // 저장소·기록 오류.
    }
    _restored.complete();
    if (!_closed) {
      _startReminders();
      engine.start();
    }
  }

  Future<void>? _restoring;

  /// 닫힌 페이지가 남긴 치던 글을 저장한다 (`typed_replay.dart`). 이번 실행의 당겨오기가 성공한 뒤에만 한다: 다른 기기가 바꾼
  /// 값을 보고 정한다. 메모리 DB 모드는 기록하지 않으므로 아무것도 하지 않는다.
  Future<void> _restoreTyped() {
    final journal = this.journal;
    if (journal == null) {
      return Future<void>.value();
    }
    return _restoring ??= () async {
      try {
        await store.ensureOpen();
        if (!await engine.firstPulled) {
          return;
        }
        // 앞으로 돌아온 때: 그때 시작한 당겨오기를 기다린다. 실패했으면 다음에 한다.
        await engine.runningPull;
        if (!_closed && !engine.pullFailed && store.isPersistent) {
          await replayTypedText(
            journal: journal,
            engine: engine,
            store: store,
            checklistAddDrafts: checklistAddDrafts,
          );
        }
      } on Object {
        // 기록은 남아 있다: 다음에 다시 한다.
      } finally {
        _restoring = null;
      }
    }();
  }

  bool _closed = false;

  bool _ending = false;

  /// [end] 를 불렀다: 열린 창은 닫히며 글을 맡기고, 저장은 [trackClosing] 으로 알린다.
  bool get ending => _ending;

  bool _loggedOut = false;

  final _written = Completer<void>();

  /// [dispose] 에서 닫히는 화면이 맡긴 저장이 모두 끝났다. 다음 묶음은 이 뒤에 연다.
  Future<void> get written => _written.future;
  final Set<Future<void> Function()> _endHooks = {};
  final List<Future<void>> _closing = [];

  /// 세션이 끝날 때 치던 글을 로컬에 내릴 화면이 걸어 둔다.
  void addEndHook(Future<void> Function() hook) => _endHooks.add(hook);

  void removeEndHook(Future<void> Function() hook) => _endHooks.remove(hook);

  /// [dispose] 는 [work] 가 끝난 뒤에 DB 를 닫는다.
  void trackClosing(Future<void> work) =>
      _closing.add(work.then<void>((_) {}, onError: (Object _) {}));

  final Set<Future<Set<TypedPlace>> Function()> _saveHooks = {};
  final Set<Future<void>> _saving = {};

  /// 로그아웃 전에 치던 글을 저장하고 저장하지 못한 곳을 돌려줄 화면이 걸어 둔다.
  void addSaveHook(Future<Set<TypedPlace>> Function() hook) =>
      _saveHooks.add(hook);

  void removeSaveHook(Future<Set<TypedPlace>> Function() hook) =>
      _saveHooks.remove(hook);

  /// 닫힌 화면이 맡긴 저장. [saveTypedText] 가 끝나기를 기다린다.
  void trackSave(Future<Object?> work) {
    late final Future<void> tracked;
    tracked = work
        .then<void>((_) {}, onError: (Object _) {})
        .whenComplete(() => _saving.remove(tracked));
    _saving.add(tracked);
  }

  /// 로그아웃을 누른 뒤, 끊기 **전에** (ITEM-116, 사람 결정 2026-12-27): 치던 글 가운데 저장할 수 있는 것을 저장하고, 저장하지
  /// 못하고 남는 곳을 돌려준다. 비었으면 잃을 글이 없다. 아무것도 지우지 않는다. 저장은 로컬 DB 까지다(대기열은 남아 다음에 보낸다).
  Future<Set<TypedPlace>> saveTypedText() async {
    final left = <TypedPlace>{};
    const limit = Duration(milliseconds: logoutSaveTimeoutMs);
    // 웹: 닫힌 페이지가 남긴 글도 저장해 본다. 당겨오기를 기다려야 해서 끝나지 않을 수 있다. 남으면 아래 기록 확인에 걸린다.
    if (journal?.hasOtherPageEntries ?? false) {
      try {
        await _restoreTyped().timeout(limit);
      } on Object {
        // 기록은 남아 있다.
      }
    }
    try {
      await _saveInto(left).timeout(limit);
    } on Object {
      left.add(TypedPlace.pending);
    }
    if (quickAddDrafts.unsent(QuickAddDraftKey.general)) {
      left.add(TypedPlace.quickAdd);
    }
    if (quickAddDrafts.unsent(QuickAddDraftKey.subtask)) {
      left.add(TypedPlace.subtask);
    }
    // 지우려는 할 일의 글도 센다: 삭제가 충돌·실패로 취소되면 살아 남는데 로그아웃이 글을 지운다.
    if (checklistAddDrafts.values.any((text) => text.trim().isNotEmpty)) {
      left.add(TypedPlace.add);
    }
    if (unsaved.windows.isNotEmpty) {
      left.add(TypedPlace.window);
    }
    // 웹: 로그아웃은 다른 탭·닫힌 페이지의 기록도 지우므로 이 탭에 남은 것이 있어도 함께 알린다.
    if (journal?.hasOtherPageEntries ?? false) {
      left.add(TypedPlace.otherPage);
    }
    // 이 탭이 적었는데 화면에서 걸리지 않고 남은 것 (닫은 상세의 저장 실패).
    if (left.isEmpty && (journal?.hasEntries ?? false)) {
      left.add(TypedPlace.pending);
    }
    return left;
  }

  Future<void> _saveInto(Set<TypedPlace> left) async {
    await _draftsLoaded;
    for (final hook in [..._saveHooks]) {
      left.addAll(await hook());
    }
    await quickAddDrafts.settled;
    while (_saving.isNotEmpty) {
      await Future.wait([..._saving]);
    }
    if (draftRows.enabled) {
      // 읽지 못해 화면에 되살리지 못한 지난 글이 남아 있을 수 있다.
      for (final key in (await store.drafts()).keys) {
        if (key.startsWith('add:')) {
          left.add(TypedPlace.add);
        } else if (key.startsWith('quick:${QuickAddDraftKey.general.name}')) {
          left.add(TypedPlace.quickAdd);
        } else if (key.startsWith('quick:${QuickAddDraftKey.subtask.name}')) {
          left.add(TypedPlace.subtask);
        }
      }
    }
  }

  /// 로그아웃을 누르고 [saveTypedText] 뒤, 끊기 **전에** (6A D5, 결A12): 대기 중인 삭제를 모두 대기열에 넣고 한 번 보낸다.
  /// 오프라인이면 대기열에 남아 같은 계정으로 다시 들어오면 보낸다. 실패·시간 초과는 로그아웃을 막지 않는다.
  Future<void> confirmDeletesForLogout() async {
    try {
      await () async {
        await actions.confirmAll();
        await engine.flush(force: true);
      }().timeout(const Duration(milliseconds: logoutSendTimeoutMs));
    } on Object {
      // 보내지 못한 것은 대기열에 남는다.
    }
  }

  /// 사용자가 로그아웃을 눌렀다: 이 계정의 치던 글 기록과 저장 전 글을 지운다 (사람 결정 2026-12-26). 세션이 끊긴 것만으로는
  /// 지우지 않는다.
  void eraseTypedText() {
    _loggedOut = true;
    journal?.eraseForLogout();
    draftRows.erase();
  }

  /// 로그아웃이 실패해 로그인한 채 남았다: 뒤에 세션이 끊기면 저장 전 글을 넘긴다.
  void logoutFailed() {
    _loggedOut = false;
    draftRows.resume();
  }

  /// 이 묶음이 끝났다([end] 뒤).
  bool get ended => _ending;

  /// 로그아웃·세션 끊김·계정 전환. 창을 닫기 **전에** 부른다: 동기화를 멈추고(다음 사람의 세션으로 보내지 않게) 열린 화면의 글을
  /// 로컬 DB 에 내리기 시작한다. 돌려주는 값은 같은 계정이 다시 들어올 때 넘길 저장 전 글이다. 스스로 로그아웃했으면(이 탭이든
  /// 다른 탭이든) null.
  UnsavedTexts? end() {
    _ending = true;
    _closed = true;
    engine.stopSync();
    for (final hook in [..._endHooks]) {
      trackClosing(hook());
    }
    // 화면의 저장을 부른 뒤에 대기 중인 삭제를 대기열에 넣는다 (D5: 만료·계정 전환). DB 는 이것이 끝난 뒤에 닫는다.
    trackClosing(actions.confirmAll());
    actions.close();
    quickAddDrafts.flushOpen();
    final journal = this.journal;
    if (_loggedOut || (journal?.erasedSinceOpened ?? false)) {
      _clearOnLogout();
      return null;
    }
    // 웹: 치던 「항목 추가」 글은 기록 장치가 갖고 있다가 다시 넣는다. 두 곳에서 되살리면 항목과 칸에 두 번 생긴다.
    return journal != null && store.isPersistent
        ? unsaved.withoutChecklistAdd()
        : unsaved;
  }

  /// 로그아웃으로 끝났다: 예약·떠 있는 알림을 지우고 주기 작업을 취소한다. `signOut` 의 성공에 기대지 않는다.
  void _clearOnLogout() {
    final clearing = reminders?.clear();
    if (clearing != null) {
      trackClosing(clearing);
    }
    final periodic = backgroundSync?.cancelPeriodic();
    if (periodic != null) {
      trackClosing(periodic);
    }
  }

  Future<void> dispose() async {
    _closed = true;
    actions.close();
    if (_started) {
      _lifecycle.detach();
    }
    // 같은 프레임에서 닫히는 화면들이 저장을 맡긴 뒤에 이어 가고, 그 저장이 끝난 뒤에 기록의 잠금을 놓고 DB 를 닫는다.
    do {
      await Future<void>.value();
      final pending = [..._closing];
      _closing.clear();
      await Future.wait(pending);
    } while (_closing.isNotEmpty);
    // 끊긴 세션: 저장이 끝난 상태로 한 번 맞춘다. 다음 묶음이 열리기 전에 끝내 앞 계정의 것이 뒤에 걸리지 않게.
    if (_ending) {
      _startReminders(); // 다시 넣기가 끝나기 전에 끊겼다. 로그아웃으로 멈춘 것은 다시 시작하지 않는다
      await reminders?.finish();
    } else {
      await reminders?.stop();
    }
    unawaited(_reminderSaved.close());
    if (!_written.isCompleted) {
      _written.complete();
    }
    journal?.close(); // 더 적지 않고 잠금만 놓는다 (기록은 남긴다)
    await _recovery?.cancel();
    timeZones.dispose();
    pro.dispose();
    unawaited(backgroundSync?.stop());
    engine.dispose();
    await store.close();
  }
}
