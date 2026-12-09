import 'dart:async';

import 'package:todo_app/dev/auth_probe_auth.dart';

/// 가짜 인증 이벤트 원천: 재설정 링크 결과를 테스트가 직접 내보낸다 (`TodoApp(auth: ...)`, 앱 링크·코드 교환 흉내).
class FakeLinkAuth implements ProbeAuth {
  FakeLinkAuth({List<ProbeAuthEvent> replay = const []}) : _replay = replay;

  final List<ProbeAuthEvent> _replay;
  final _controller = StreamController<ProbeAuthEvent>.broadcast(sync: true);

  @override
  String? currentUserEmail;

  @override
  Stream<ProbeAuthEvent> get events => Stream<ProbeAuthEvent>.multi((c) {
        _replay.forEach(c.add);
        final sub = _controller.stream.listen(c.add);
        c.onCancel = sub.cancel;
      }, isBroadcast: true);

  void emit(ProbeAuthEvent event) => _controller.add(event);

  @override
  Future<void> signIn({required String email, required String password}) async {}

  @override
  Future<void> signOut() async {}

  @override
  Future<void> requestPasswordReset({required String email, required String redirectTo}) async {}
}
