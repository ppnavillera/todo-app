import 'package:drift/drift.dart';

import 'tables.dart';

part 'app_database.g.dart';

/// 로컬 DB (drift). 사용자마다 따로 둔다 (Q32). 화면은 이 DB 를 읽는다 (B-flutter §4.3).
///
/// 스키마 버전 2 (스프린트 3): 00 §2.2 의 나머지 테이블 11개를 더했다. 버전 1 파일은 새 테이블만 만들어 이어받는다.
/// 버전 3 (5C): 기기 전용 표 `device_values` 하나. 앞 버전의 행·대기열·적어 둔 글은 그대로다.
@DriftDatabase(
  tables: [
    Lists,
    Tasks,
    WriteQueue,
    SyncCursors,
    ChecklistItems,
    Attachments,
    FocusRecords,
    FocusSegments,
    SortOrders,
    Pins,
    Tags,
    ListGroups,
    UserSettings,
    Entitlements,
    PlanLimits,
    DeviceValues,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 3;

  /// 스키마 버전 2 에서 더한 테이블 (이어받기 때 이것만 만든다).
  List<TableInfo<Table, dynamic>> get _tablesAddedInV2 => [
        checklistItems,
        attachments,
        focusRecords,
        focusSegments,
        sortOrders,
        pins,
        tags,
        listGroups,
        userSettings,
        entitlements,
        planLimits,
      ];

  /// `tags` 의 자연 키: 서버는 (`user_id`, `lower(name)`) 유일이고 로컬은 사용자별 DB 라 `lower(name)` 유일 (Q59).
  static const String tagsNameIndexSql = 'CREATE UNIQUE INDEX IF NOT EXISTS tags_lower_name ON tags (lower(name))';

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await customStatement(tagsNameIndexSql);
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            for (final table in _tablesAddedInV2) {
              await m.createTable(table);
            }
            await customStatement(tagsNameIndexSql);
          }
          if (from < 3) {
            await m.createTable(deviceValues);
          }
        },
      );
}
