import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum ResetLinkFailure {
  /// 만료됐거나 이미 쓴 링크.
  expired,

  /// 그 밖.
  invalid,
}

/// 재설정 메일 링크가 이번 실행에 남긴 결과 (00 §6 비밀번호 재설정, 4A-1 계약 단계 2).
/// [recoveryCaught] 는 링크로 온 재설정용 세션(재설정 이벤트·코드 교환 성공)이 있다는 뜻이다 — 일반 로그인 세션만으로는 false.
/// [failure] 는 링크를 처리하지 못한 까닭의 갈래다. 링크에 실려 온 글은 담지 않는다: 남이 만든 링크의 글이 앱 화면에 나오면
/// 안 된다 (보안 검토 L8).
@immutable
class ResetLinkStatus {
  const ResetLinkStatus({this.recoveryCaught = false, this.failure});

  static const ResetLinkStatus none = ResetLinkStatus();

  final bool recoveryCaught;
  final ResetLinkFailure? failure;

  @override
  bool operator ==(Object other) => other is ResetLinkStatus && other.recoveryCaught == recoveryCaught && other.failure == failure;

  @override
  int get hashCode => Object.hash(recoveryCaught, failure);
}

/// 재설정 화면이 듣는 링크 결과. `TodoApp` 이 실제 이벤트를 받는 것으로 덮어쓰고, 기본은 「링크 결과 없음」이다.
final resetLinkProvider = Provider<ValueNotifier<ResetLinkStatus>>((ref) => ValueNotifier<ResetLinkStatus>(ResetLinkStatus.none));
