import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../recovery_events.dart';

/// 복구 경로 표지 (3B 계약 단계 2 의 6번, Q68 임시). 값·제목 없는 고정 문구 하나다.
/// 디버그 apk 에서 `debugPrint` 는 logcat 태그 `flutter` 로 나온다 (`dart:developer` `log` 는 logcat 에 안 나오고
/// `print` 는 `avoid_print` 린트에 걸린다). 평가자가 이 표지로 복구 신호 경로가 돌았는지 가린다(B13 (다)·B14 (마)).
const String recoveryMarker = '[sync-recovery] recovered';

/// `connectivity_plus` 의 결과 목록이 「연결 없음」인가. 목록이 비었거나 모두 `none` 이면 연결 없음이다 (Q68).
bool isOfflineResults(List<ConnectivityResult> results) =>
    results.isEmpty || results.every((r) => r == ConnectivityResult.none);

/// 안드로이드(웹이 아닌 `dart:io` 플랫폼): 「연결 없음 → 연결됨」 전환마다 하나씩 내보낸다 (00 §8.1 「네트워크 복구」, Q31·Q68).
/// 판정은 [recoveryEvents] 한 곳이 하고, 여기서는 플러그인의 변화 스트림·현재 상태 조회를 넣고 표지를 남길 뿐이다.
Stream<void> networkRecoveryEvents() {
  final connectivity = Connectivity();
  return recoveryEvents<List<ConnectivityResult>>(
    changes: connectivity.onConnectivityChanged,
    current: connectivity.checkConnectivity,
    isOffline: isOfflineResults,
  ).map((_) => debugPrint(recoveryMarker));
}
