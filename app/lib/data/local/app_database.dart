import 'package:drift/drift.dart';

import 'tables.dart';

part 'app_database.g.dart';

/// 로컬 DB (drift). 사용자마다 따로 둔다 (Q32). 화면은 이 DB 를 읽는다 (B-flutter §4.3).
@DriftDatabase(tables: [Lists, Tasks, WriteQueue, SyncCursors])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 1;
}
