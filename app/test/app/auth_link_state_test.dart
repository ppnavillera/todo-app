import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/auth_link_state.dart';
import 'package:todo_app/features/auth/auth_link_events.dart';
import 'package:todo_app/features/auth/reset_link.dart';

/// 처음 듣는 쪽에게 이번 실행의 링크 결과를 먼저 다시 보내 주는 가짜 (원본 인증 이벤트의 성질).
class _FakeLinkEvents implements AuthLinkEvents {
  _FakeLinkEvents({this.replay = const []});

  final List<AuthLinkEvent> replay;
  final _live = StreamController<AuthLinkEvent>.broadcast(sync: true);

  void emit(AuthLinkEvent event) => _live.add(event);

  @override
  Stream<AuthLinkEvent> get events async* {
    yield* Stream.fromIterable(replay);
    yield* _live.stream;
  }
}

void main() {
  group('00 §6 비밀번호 재설정 링크 결과 (4A-2 권장 수정 5, K7 (가))', () {
    test('00 §6 링크 이벤트 인터페이스만으로 재설정 신호 → 링크 결과 있음, 로그아웃 → 지워짐', () async {
      final source = _FakeLinkEvents();
      final state = AuthLinkState(source);
      addTearDown(state.dispose);
      var results = 0;
      state.linkResults.listen((_) => results++);
      await Future<void>.delayed(Duration.zero);

      expect(state.value, ResetLinkStatus.none);
      expect(state.hadLinkResult, isFalse);

      source.emit(const AuthLinkRecoveryCaught());
      expect(state.value, const ResetLinkStatus(recoveryCaught: true));
      expect(state.hadLinkResult, isTrue);
      expect(results, 1);

      source.emit(const AuthLinkSignedOut());
      expect(state.value, ResetLinkStatus.none);
      expect(results, 1, reason: '로그아웃은 링크 결과가 아니다');
    });

    test('00 §6 링크 처리 실패 → 갈래만 남고 링크 결과로 센다', () async {
      final source = _FakeLinkEvents();
      final state = AuthLinkState(source);
      addTearDown(state.dispose);
      var results = 0;
      state.linkResults.listen((_) => results++);
      await Future<void>.delayed(Duration.zero);

      source.emit(const AuthLinkCodeFailed());
      expect(
        state.value,
        const ResetLinkStatus(failure: ResetLinkFailure.invalid),
      );
      expect(state.hadLinkResult, isTrue);
      expect(results, 1);
      source.emit(const AuthLinkCodeFailed(expired: true));
      expect(
        state.value,
        const ResetLinkStatus(failure: ResetLinkFailure.expired),
      );
    });

    test('00 §6 듣기 전에 이미 끝난 링크 결과는 듣는 순간 다시 받아 hadLinkResult 가 켜진다', () async {
      final source = _FakeLinkEvents(replay: const [AuthLinkRecoveryCaught()]);
      final state = AuthLinkState(source);
      addTearDown(state.dispose);
      await Future<void>.delayed(Duration.zero);

      expect(state.hadLinkResult, isTrue);
      expect(state.value, const ResetLinkStatus(recoveryCaught: true));
    });
  });
}
