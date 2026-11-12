import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app_services.dart';
import 'package:todo_app/app/sync_session.dart';
import 'package:todo_app/features/auth/auth_service.dart';

import 'sync_harness.dart';

/// 가짜 인증. 로그인 호출 값을 기록하고, [failure] 가 있으면 그것으로 실패한다.
class FakeAuthService implements AuthService {
  FakeAuthService({String? userId}) : _userId = userId;

  String? _userId;
  final _changes = StreamController<String?>.broadcast();
  final List<({String email, String password})> signInCalls = [];

  /// 로그인에 성공하면 이 사용자 ID 가 된다.
  String signedInUserId = 'user-a';
  AuthFailure? failure;

  @override
  String? get currentUserId => _userId;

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
  AppTestBed({String? signedInUserId, SyncHarness? harness})
      : auth = FakeAuthService(userId: signedInUserId),
        harness = harness ?? SyncHarness.create() {
    services = AppServices(
      auth: auth,
      openSession: (userId) => SyncSession(userId: userId, store: this.harness.store, engine: this.harness.engine),
    );
  }

  final FakeAuthService auth;
  final SyncHarness harness;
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
