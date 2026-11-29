@TestOn('vm')
library;

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/platform/connectivity/android/connectivity_android.dart';

/// 안드로이드 어댑터의 「연결 없음」 판정과 표지 문구 (00 §8.1 「네트워크 복구」, Q68). 플러그인 채널은 부르지 않는다.
void main() {
  test(
    '§8.1 Q68 connectivity_plus 결과가 비었거나 모두 none 이면 연결 없음, 하나라도 다른 값이면 연결됨',
    () {
      expect(isOfflineResults(const []), isTrue);
      expect(isOfflineResults(const [ConnectivityResult.none]), isTrue);
      expect(isOfflineResults(const [ConnectivityResult.wifi]), isFalse);
      expect(isOfflineResults(const [ConnectivityResult.mobile]), isFalse);
      expect(
        isOfflineResults(const [
          ConnectivityResult.wifi,
          ConnectivityResult.vpn,
        ]),
        isFalse,
      );
      expect(
        isOfflineResults(const [
          ConnectivityResult.none,
          ConnectivityResult.wifi,
        ]),
        isFalse,
      );
    },
  );

  test('§8.1 Q68 복구 표지는 값·제목 없는 고정 문구다 (평가자가 logcat 에서 찾는 문자열)', () {
    expect(recoveryMarker, '[sync-recovery] recovered');
  });
}
