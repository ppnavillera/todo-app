import 'package:drift_flutter/drift_flutter.dart';

import 'app_database.dart';

/// 사용자 ID 로 로컬 DB 를 연다 (Q32: 이름에 사용자 ID 를 넣어 계정마다 따로 둔다).
/// 웹은 `web/sqlite3.wasm`·`web/drift_worker.js`, 안드로이드는 SQLite 파일을 쓴다.
/// 웹 로컬 저장이 막혀 메모리 DB 로 내려가는 처리와 「오프라인 사용 불가」 표시는 3단계에 남는다.
AppDatabase openAppDatabase(String userId) => AppDatabase(
      driftDatabase(
        name: localDatabaseName(userId),
        web: DriftWebOptions(
          sqlite3Wasm: Uri.parse('sqlite3.wasm'),
          driftWorker: Uri.parse('drift_worker.js'),
        ),
      ),
    );

/// 로컬 DB 이름 규칙 (Q32). 사용자가 다르면 이름이 다르다.
String localDatabaseName(String userId) => 'todo_$userId';
