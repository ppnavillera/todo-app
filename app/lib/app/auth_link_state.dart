import 'dart:async';

import 'package:flutter/foundation.dart';

import '../features/auth/auth_link_events.dart';
import '../features/auth/reset_link.dart';

/// 링크 결과 이벤트(`AuthLinkEvents.events`, 처음 듣는 쪽에 이번 실행의 링크 결과를 다시 보내 준다)에서 재설정 링크 결과를 모아 둔다.
/// 이 파일은 `features/auth` 의 이벤트 인터페이스만 안다. 0단계 확인용 인증 호출(`lib/dev`)을 그 인터페이스로 바꾸는 어댑터는
/// `app/app.dart` 에 있어서, 0단계 확인 화면이 지워질 때 어댑터와 그 한 곳의 입력만 바꾸면 된다.
class AuthLinkState extends ValueNotifier<ResetLinkStatus> {
  AuthLinkState(AuthLinkEvents source) : super(ResetLinkStatus.none) {
    _sub = source.events.listen(_onEvent);
  }

  StreamSubscription<AuthLinkEvent>? _sub;
  final _results = StreamController<void>.broadcast(sync: true);

  /// 링크 결과(재설정 신호·코드 교환 성공/실패)가 올 때마다 알린다 (안드로이드에서 앱 링크로 열렸을 때 재설정 화면을 열려고).
  Stream<void> get linkResults => _results.stream;

  /// 이번 실행에서 링크 결과를 받은 적이 있다.
  bool hadLinkResult = false;

  void _onEvent(AuthLinkEvent event) {
    switch (event) {
      case AuthLinkSignedOut():
        value = ResetLinkStatus.none;
      case AuthLinkRecoveryCaught():
        value = const ResetLinkStatus(recoveryCaught: true);
        _linkResult();
      case AuthLinkCodeFailed(:final expired):
        value = ResetLinkStatus(
          failure: expired
              ? ResetLinkFailure.expired
              : ResetLinkFailure.invalid,
        );
        _linkResult();
    }
  }

  void _linkResult() {
    hadLinkResult = true;
    _results.add(null);
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    unawaited(_results.close());
    super.dispose();
  }
}
