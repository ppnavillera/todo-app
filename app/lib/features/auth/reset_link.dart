import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 재설정 메일 링크가 이번 실행에 남긴 결과 (00 §6 비밀번호 재설정, 4A-1 계약 단계 2).
/// [recoveryCaught] 는 링크로 온 재설정용 세션(재설정 이벤트·코드 교환 성공)이 있다는 뜻이다 — 일반 로그인 세션만으로는 false.
/// [error] 는 링크 코드 교환이 실패했을 때의 SDK 오류 문구다 (토큰·코드 값은 없다).
@immutable
class ResetLinkStatus {
  const ResetLinkStatus({this.recoveryCaught = false, this.error});

  static const ResetLinkStatus none = ResetLinkStatus();

  final bool recoveryCaught;
  final String? error;

  @override
  bool operator ==(Object other) => other is ResetLinkStatus && other.recoveryCaught == recoveryCaught && other.error == error;

  @override
  int get hashCode => Object.hash(recoveryCaught, error);
}

/// 재설정 화면이 듣는 링크 결과. `TodoApp` 이 실제 이벤트를 받는 것으로 덮어쓰고, 기본은 「링크 결과 없음」이다.
final resetLinkProvider = Provider<ValueNotifier<ResetLinkStatus>>((ref) => ValueNotifier<ResetLinkStatus>(ResetLinkStatus.none));
