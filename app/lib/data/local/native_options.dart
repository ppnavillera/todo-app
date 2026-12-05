import 'package:drift/native.dart' show SqliteException;
import 'package:drift_flutter/drift_flutter.dart';

import '../../core/rules/policies/policies.dart';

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
/// 짧게 쉬며 다시 시도**한다. 쉬는 동안 연결을 여는 쪽(별도 isolate)만 멈추고 화면은 막지 않는다. 시계 규칙상 `Stopwatch` 로만 잰다.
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
    } on SqliteException catch (e) {
      final busy = e.resultCode == 5 || e.resultCode == 6;
      if (!busy || watch.elapsedMilliseconds >= busyTimeoutMs) {
        rethrow;
      }
      final pause = Stopwatch()..start();
      while (pause.elapsedMilliseconds < _walRetryPauseMs) {}
    }
  }
}

const int _walRetryPauseMs = 5;
