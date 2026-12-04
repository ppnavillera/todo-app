import 'package:drift_flutter/drift_flutter.dart';

import '../../platform/local_db/local_db.dart';
import 'app_database.dart';
import 'native_options.dart';
import 'storage_mode.dart';

/// 사용자 ID 로 로컬 DB 를 연다 (Q32: 이름에 사용자 ID 를 넣어 계정마다 따로 둔다).
/// 웹은 `web/sqlite3.wasm`·`web/drift_worker.js`, 안드로이드는 SQLite 파일을 쓴다.
///
/// 웹에서 브라우저가 영속 저장을 막아 drift 가 메모리 DB 로 내려가면 [mode] 에 알린다 (B-flutter §4.3, ITEM-110).
/// 감지는 `lib/platform/local_db/` 가 하고 여기에는 「메모리로 떨어졌는가」만 넘어온다. 앱 쪽 강제 스위치는 없다.
AppDatabase openAppDatabase(String userId, {LocalStorageMode? mode}) {
  final handler = mode == null ? null : webStorageResultHandler(mode.markInMemory);
  return AppDatabase(
    driftDatabase(
      name: localDatabaseName(userId),
      native: nativeDatabaseOptions(), // 안드로이드: WAL + busy timeout (본체와 백그라운드가 같은 파일을 연다, Q71)
      web: DriftWebOptions(
        sqlite3Wasm: Uri.parse('sqlite3.wasm'),
        driftWorker: Uri.parse('drift_worker.js'),
        onResult: handler == null ? null : (result) => handler(result),
      ),
    ),
  );
}

/// 로컬 DB 이름 규칙 (Q32). 사용자가 다르면 이름이 다르다.
String localDatabaseName(String userId) => 'todo_$userId';
