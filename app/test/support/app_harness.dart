import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app_services.dart';
import 'package:todo_app/app/reminder_tap.dart';
import 'package:todo_app/app/sync_session.dart';
import 'package:todo_app/data/sync/typed_journal.dart';
import 'package:todo_app/features/auth/auth_service.dart';
import 'package:todo_app/platform/background_sync/background_sync_api.dart';
import 'package:todo_app/platform/notifications/reminder_notifier.dart';

import 'fake_ports.dart';
import 'sync_harness.dart';

/// 가짜 인증. 호출 값을 기록하고, 실패 값이 있으면 그것으로 실패한다.
class FakeAuthService implements AuthService {
  FakeAuthService({String? userId}) : _userId = userId;

  String? _userId;
  final _changes = StreamController<String?>.broadcast();
  final List<({String email, String password})> signInCalls = [];
  final List<String> emailExistsCalls = [];
  final List<({String email, String password})> signUpCalls = [];
  final List<String> resetRequests = [];
  final List<String> updatePasswordCalls = [];
  int signOutCalls = 0;

  /// 로그인에 성공하면 이 사용자 ID 가 된다.
  String signedInUserId = 'user-a';
  AuthFailure? failure;

  /// `emailExists` 의 답. 기본은 「없다」.
  bool emailExistsResult = false;
  AuthFailure? emailExistsFailure;
  AuthFailure? signUpFailure;
  AuthFailure? resetRequestFailure;
  AuthFailure? updatePasswordFailure;
  AuthFailure? signOutFailure;

  /// 있으면 `signOut` 이 세션을 지우고 알린 **뒤에** 이것으로 실패한다 (SDK 는 서버 요청 전에 세션을 지운다).
  AuthFailure? signOutFailureAfterClear;

  /// `emailExists` 가 이 Completer 가 끝날 때까지 기다린다 (호출 중 상태를 보려고).
  Completer<void>? emailExistsGate;

  @override
  String? get currentUserId => _userId;

  /// 메뉴 머리에 보일 이메일 (예시 값, 계정 값이 아니다).
  String? signedInEmail = 'tester@example.com';

  @override
  String? get currentUserEmail => _userId == null ? null : signedInEmail;

  @override
  Stream<String?> get userIdChanges => _changes.stream;

  @override
  Future<void> signIn({required String email, required String password}) async {
    signInCalls.add((email: email, password: password));
    if (failure != null) {
      throw failure!;
    }
    _userId = signedInUserId;
    _changes.add(_userId);
  }

  @override
  Future<bool> emailExists(String email) async {
    emailExistsCalls.add(email);
    await emailExistsGate?.future;
    final failure = emailExistsFailure;
    if (failure != null) {
      throw failure;
    }
    return emailExistsResult;
  }

  @override
  Future<void> signUp({required String email, required String password}) async {
    signUpCalls.add((email: email, password: password));
    final failure = signUpFailure;
    if (failure != null) {
      throw failure;
    }
    _userId = signedInUserId;
    _changes.add(_userId);
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    final failure = signOutFailure;
    if (failure != null) {
      throw failure;
    }
    _userId = null;
    _changes.add(null);
    if (signOutFailureAfterClear case final failure?) {
      throw failure;
    }
  }

  @override
  Future<void> requestPasswordReset(String email) async {
    resetRequests.add(email);
    final failure = resetRequestFailure;
    if (failure != null) {
      throw failure;
    }
  }

  @override
  Future<void> updatePassword(String password) async {
    updatePasswordCalls.add(password);
    final failure = updatePasswordFailure;
    if (failure != null) {
      throw failure;
    }
  }

  /// 세션이 끊겼다(로그아웃·갱신 실패).
  void signOutRemotely() {
    _userId = null;
    _changes.add(null);
  }

  /// 인증 상태 스트림에 오류가 흘렀다(재설정 코드 교환 실패·자동 갱신 실패 등, SDK 의 `notifyException`).
  void emitError(Object error) => _changes.addError(error);

  @override
  Future<bool> refreshSession() async => true;
}

/// 위젯 테스트용 앱 서비스: 가짜 인증 + 메모리 DB·가짜 원격·가짜 시계 엔진.
class AppTestBed {
  AppTestBed({String? signedInUserId, SyncHarness? harness, BackgroundSync? backgroundSync, ReminderNotifier? reminderNotifier})
    : auth = FakeAuthService(userId: signedInUserId),
      harness = harness ?? SyncHarness.create() {
    services = AppServices(
      auth: auth,
      reminderTaps: reminderNotifier == null ? null : (ReminderTapCenter(reminderNotifier)..start()),
      openSession: (userId) {
        openSessionCalls++;
        return session = SyncSession(userId: userId, store: this.harness.store, engine: this.harness.engine, backgroundSync: backgroundSync, reminderNotifier: reminderNotifier, filePicker: filePicker, linkOpener: linkOpener, clock: this.harness.clock, scheduler: this.harness.scheduler, journalStorage: openJournal?.call() ?? journalStorage, readTimeZoneName: readTimeZoneName);
      },
    );
  }

  /// 기기 시간대 이름 읽기의 가짜 (00 §8.4). 기본은 없다(읽기 실패와 같다). 앱을 열기 전에 넣는다.
  Future<String?> Function()? readTimeZoneName;

  /// 웹의 치던 글 기록 (Q176). 기본은 없다(안드로이드와 같다). 앱을 열기 전에 넣는다.
  JournalStorage? journalStorage;

  /// 묶음을 열 때마다 새 기록 장치를 만든다 (웹은 묶음마다 새 페이지 ID). 다시 로그인하는 시험에서 쓴다.
  JournalStorage Function()? openJournal;

  /// 첨부 플랫폼 포트의 가짜 (4B-3): 고르기 호출·열린 주소를 시험이 본다.
  final FakeFilePicker filePicker = FakeFilePicker();
  final FakeLinkOpener linkOpener = FakeLinkOpener();

  /// 마지막으로 연 묶음.
  SyncSession? session;

  /// 로컬 DB·동기화 엔진 묶음을 연 횟수 (같은 사용자의 묶음이 둘 쌓이지 않는지 보려고).
  int openSessionCalls = 0;

  final FakeAuthService auth;
  /// 다시 로그인하는 시험은 새 묶음을 열기 전에 바꾼다 (앞 묶음이 엔진과 로컬 DB 를 닫는다).
  SyncHarness harness;
  late final AppServices services;
}

/// 실제 비동기(메모리 DB)와 가짜 시간(위젯 펌프)을 번갈아 돌려 화면이 가라앉을 때까지 기다린다.
Future<void> settle(WidgetTester tester, {int rounds = 6}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => pumpEventQueue());
    await tester.pump(const Duration(milliseconds: 10));
  }
}

/// 접근성 이름이 정확히 [label] 인 노드.
Finder semantics(String label) => find.bySemanticsLabel(label);

/// 접근성 이름이 [label] 로 시작하는 노드 (오류 줄처럼 이름 뒤에 값이 붙어 합쳐진 것).
Finder semanticsStarting(String label) => find.bySemanticsLabel(RegExp('^${RegExp.escape(label)}'));

/// 화면을 내리고 남은 타이머(drift 스트림 정리 등)를 비운다. 위젯 테스트 본문 끝에서 부른다.
Future<void> closeApp(WidgetTester tester, AppTestBed bed) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await settle(tester, rounds: 8);
  await tester.runAsync(bed.harness.dispose);
  await tester.pump(const Duration(milliseconds: 10));
}

/// 가짜 주기 동기화: 호출 횟수만 센다.
class FakeBackgroundSync implements BackgroundSync {
  int starts = 0;
  int stops = 0;
  int cancels = 0;

  @override
  Future<void> start() async => starts++;

  @override
  Future<void> stop() async => stops++;

  @override
  Future<void> cancelPeriodic() async => cancels++;
}
