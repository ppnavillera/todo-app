import 'package:drift_flutter/drift_flutter.dart';

import '../../core/rules/policies/policies.dart';
import '../../platform/local_db/blocking_pause.dart';

/// 안드로이드(네이티브) 로컬 DB 를 여는 옵션 한 곳 (B-flutter §4.3, 00 §8.1, Q65·Q71 (1)).
/// 프로덕션(`open_database.dart`)과 단위 테스트가 **같은 이 함수**로 만든다.
///
/// 앱 본체와 백그라운드 작업(둘째 Flutter 엔진)이 같은 SQLite 파일을 동시에 열 수 있다. 그래서 연결을 열 때마다
/// - `busy_timeout`: 다른 연결이 쓰기 잠금을 쥐고 있으면 이 시간까지 기다렸다가 `SQLITE_BUSY` 를 낸다. **WAL 전환보다 먼저 건다.**
/// - `journal_mode=WAL`: 읽는 쪽이 쓰는 쪽을 막지 않는다. 이미 있는 파일(저널 모드 `delete`)도 처음 열릴 때 WAL 로 바뀐다.
///
/// `setup` 은 연결을 여는 쪽(별도 isolate)에서 돈다. `package:sqlite3` 를 가져오지 않고 타입은 추론에 맡긴다.
/// 값은 정수 하나만 붙잡는다(시험에서 짧게 넘길 수 있다). `shareAcrossIsolates` 는 켜지 않는다 — 별도 Flutter 엔진 사이에서는 동작하지 않는다.
/// [databasePath]·[tempDirectoryPath] 는 플러그인 없이 열어 보는 시험용이다(프로덕션은 비워 둔다).
DriftNativeOptions nativeDatabaseOptions({
  int busyTimeoutMs = sqliteBusyTimeoutMs,
  Future<String> Function()? databasePath,
  Future<String?> Function()? tempDirectoryPath,
}) => DriftNativeOptions(
  databasePath: databasePath,
  tempDirectoryPath: tempDirectoryPath,
  setup: (db) {
    // busy_timeout 은 WAL 전환보다 먼저 건다(전환 뒤의 쓰기 대기에 필요).
    db.execute('PRAGMA busy_timeout=$busyTimeoutMs');
    _enableWal(db, busyTimeoutMs);
  },
);

/// WAL 로 바꾼다. **이미 WAL 이면 아무것도 하지 않는다**(잠금을 잡지 않는다).
///
/// 저널 모드를 `delete` 에서 WAL 로 **처음** 바꾸는 문장은 다른 연결이 잠금을 쥐고 있으면 busy timeout 을 기다리지 않고 바로
/// `SQLITE_BUSY`(5)로 실패한다(SQLite 의 전환은 독점 잠금을 바로 잡으려 한다). 새로 설치한 앱에서 로그인 직후 본체와 첫 주기 작업이
/// 같은 DB 를 동시에 처음 열면 이 경합이 나서 첫 실행이 `end error 5` 로 끝났다(3C 기기 확인). 그래서 전환만 **busy timeout 동안
/// 짧게 쉬며 다시 시도**한다. 쉬는 동안 연결을 여는 쪽(별도 isolate)의 스레드만 멈추고 화면은 막지 않는다. 쉴 때는 CPU 를 쓰지 않는
/// `lib/platform/local_db/blocking_pause.dart`(안드로이드는 표준 `sleep`)를 쓴다(`setup` 은 동기 함수라 `await` 를 못 쓴다). 시계 규칙상 경과는 `Stopwatch` 로만 잰다.
///
/// 이 파일은 웹 빌드에도 들어간다. 그래서 `package:drift/native.dart`(→ `dart:ffi`)를 가져오지 않고, 플랫폼 분기도 하지 않고, 오류 종류는 던져진 예외의
/// `resultCode`(SQLite 기본 결과 코드)를 동적으로 읽어 구분한다. `setup` 은 안드로이드(네이티브)에서만 불린다.
void _enableWal(dynamic db, int busyTimeoutMs) {
  final watch = Stopwatch()..start();
  while (true) {
    final mode = db.select('PRAGMA journal_mode').first.values.first;
    if (mode == 'wal') {
      return;
    }
    try {
      db.execute('PRAGMA journal_mode=WAL');
      return;
    } catch (e) {
      if (!_isBusy(e) || watch.elapsedMilliseconds >= busyTimeoutMs) {
        rethrow;
      }
      blockingPause(const Duration(milliseconds: _walRetryPauseMs));
    }
  }
}

/// SQLite `SQLITE_BUSY`(5)·`SQLITE_LOCKED`(6) 인가. 예외 종류(`SqliteException`)를 가져오지 않고 `resultCode` 만 읽는다.
bool _isBusy(Object e) {
  try {
    final code = (e as dynamic).resultCode;
    return code == 5 || code == 6;
  } catch (_) {
    return false; // resultCode 가 없는 예외는 SQLite 오류가 아니다
  }
}

/// WAL 전환을 다시 시도하기 전에 쉬는 시간(밀리초). 값에 명세 근거는 없다 — 잠금을 쥔 쪽이 곧 끝날 수 있어 5초(busy timeout) 동안
/// 한 번에 오래 자지 않고 잘게 나눠 보는 크기로 고른 구현 상수다(바뀌어도 규칙·정책에 영향 없음, 최대 대기는 busy timeout 이 정한다).
const int _walRetryPauseMs = 5;
