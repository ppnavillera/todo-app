import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../recovery_events.dart';

/// 복구 경로 표지 (3B 계약 단계 2 의 6번, Q68 임시). 값·제목 없는 고정 문구 하나다.
/// 디버그 apk 에서 `debugPrint` 는 logcat 태그 `flutter` 로 나온다 (`dart:developer` `log` 는 logcat 에 안 나오고
/// `print` 는 `avoid_print` 린트에 걸린다). 평가자가 이 표지로 복구 신호 경로가 돌았는지 가린다(B13 (다)·B14 (마)).
const String recoveryMarker = '[sync-recovery] recovered';

/// `connectivity_plus` 의 결과 목록에서 연결 종류 집합을 뽑는다. `none` 은 종류가 아니다 — 목록이 비었거나 모두 `none` 이면
/// 빈 집합 = 연결 없음이다 (Q68). 순서·중복은 집합이라 상관없다 (Q75).
Set<Object> connectionTypes(List<ConnectivityResult> results) => {
  for (final r in results)
    if (r != ConnectivityResult.none) r,
};

/// 안드로이드(웹이 아닌 `dart:io` 플랫폼): 「연결 없음 → 연결됨」 전환(복구, Q31·Q68)과 연결된 채 연결 종류가 바뀌는 것
/// (네트워크 바뀜, Q75)마다 하나씩 내보낸다. 판정은 [networkEvents] 한 곳이 하고, 여기서는 플러그인의 변화 스트림·현재 상태
/// 조회를 넣고 **복구일 때만** 표지를 남긴다 (종류만 바뀔 때는 표지 없음).
Stream<void> networkRecoveryEvents() {
  final connectivity = Connectivity();
  return networkEvents<List<ConnectivityResult>>(
    changes: connectivity.onConnectivityChanged,
    current: connectivity.checkConnectivity,
    typesOf: connectionTypes,
  ).map((event) {
    if (event == NetworkEvent.recovered) {
      debugPrint(recoveryMarker);
    }
  });
}

/// 안드로이드: 연결 종류가 하나라도 있는가 (`connectivity_plus` 의 현재 상태). 조회가 실패하면 연결된 것으로 본다 (서버 요청이 실패로 알린다).
Future<bool> networkIsOnline() async {
  try {
    return connectionTypes(await Connectivity().checkConnectivity()).isNotEmpty;
  } on Object {
    return true;
  }
}
