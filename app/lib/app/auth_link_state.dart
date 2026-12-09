import 'dart:async';

import 'package:flutter/foundation.dart';

import '../dev/auth_probe_auth.dart';
import '../features/auth/reset_link.dart';

/// 인증 이벤트(`ProbeAuth.events`, 처음 듣는 쪽에 이번 실행의 링크 결과를 다시 보내 준다)에서 재설정 링크 결과만 뽑아 둔다.
/// `lib/dev` 의 인증 이벤트를 쓰는 것은 이 파일 하나다 — 0단계 확인 화면이 지워질 때 이 파일의 입력만 바꾸면 된다.
class AuthLinkState extends ValueNotifier<ResetLinkStatus> {
  AuthLinkState(ProbeAuth auth) : super(ResetLinkStatus.none) {
    _sub = auth.events.listen(_onEvent);
  }

  StreamSubscription<ProbeAuthEvent>? _sub;
  final _results = StreamController<void>.broadcast(sync: true);

  /// 링크 결과(재설정 신호·코드 교환 성공/실패)가 올 때마다 알린다 (안드로이드에서 앱 링크로 열렸을 때 재설정 화면을 열려고).
  Stream<void> get linkResults => _results.stream;

  /// 이번 실행에서 링크 결과를 받은 적이 있다.
  bool hadLinkResult = false;

  void _onEvent(ProbeAuthEvent event) {
    switch (event) {
      case ProbeSignedIn():
        break;
      case ProbeSignedOut():
        value = ResetLinkStatus.none;
      case ProbePasswordRecovery() || ProbeCodeExchangeSucceeded():
        value = const ResetLinkStatus(recoveryCaught: true);
        _linkResult();
      case ProbeCodeExchangeFailed(:final message):
        value = ResetLinkStatus(error: message);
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
