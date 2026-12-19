@TestOn('vm')
library;

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/platform/connectivity/android/connectivity_android.dart';

/// 안드로이드 어댑터의 「연결 없음」 판정과 표지 문구 (00 §8.1 「네트워크 복구」, Q68). 플러그인 채널은 부르지 않는다.
void main() {
  test(
    '§8.1 Q68 connectivity_plus 결과가 비었거나 모두 none 이면 연결 없음(빈 집합), 하나라도 다른 값이면 연결됨',
    () {
      expect(connectionTypes(const []), isEmpty);
      expect(connectionTypes(const [ConnectivityResult.none]), isEmpty);
      expect(connectionTypes(const [ConnectivityResult.wifi]), {
        ConnectivityResult.wifi,
      });
      expect(connectionTypes(const [ConnectivityResult.mobile]), {
        ConnectivityResult.mobile,
      });
      expect(
        connectionTypes(const [
          ConnectivityResult.wifi,
          ConnectivityResult.vpn,
        ]),
        {ConnectivityResult.wifi, ConnectivityResult.vpn},
      );
      expect(
        connectionTypes(const [
          ConnectivityResult.none,
          ConnectivityResult.wifi,
        ]),
        {ConnectivityResult.wifi},
      );
    },
  );

  test('§8.1 Q68·Q75 같은 종류를 다른 순서·중복으로 줄 세워도 같은 집합이다', () {
    expect(
      connectionTypes(const [ConnectivityResult.wifi, ConnectivityResult.vpn]),
      connectionTypes(const [
        ConnectivityResult.vpn,
        ConnectivityResult.wifi,
        ConnectivityResult.wifi,
      ]),
    );
  });

  test('§8.1 Q68 복구 표지는 값·제목 없는 고정 문구다 (평가자가 logcat 에서 찾는 문자열)', () {
    expect(recoveryMarker, '[sync-recovery] recovered');
  });
}
