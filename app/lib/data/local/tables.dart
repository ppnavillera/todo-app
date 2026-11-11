import 'package:drift/drift.dart';

// 로컬 DB 테이블 (B-flutter §2 data/local). 열 이름은 서버(00 §2.1~§2.3)와 같은 snake_case 다.
// drift 가 Dart 이름 camelCase 를 snake_case 로 바꾼다 (createdAt → created_at).
//
// 시각 열은 서버가 준 문자열을 그대로 TEXT 로 보관한다:
//  - 시점(timestamptz): 마이크로초까지 있는 서버 문자열 (웹 DateTime 은 밀리초라 문자열로 둔다, 00 §8.2).
//  - 시간대 없는 벽시계(start_local·due_local·repeat_first_date): 시간대 변환 없이 문자열 그대로.
// 배열 열(tags·ex_dates·reminders)은 JSON 문자열로 둔다.

/// 00 §2.2 `lists` — 공통 열(§2.1) + `name`, `color`, `group_id`, `is_closed`, `is_inbox`, `view_mode`,
/// `smart_list_mode`, `group_by`, `sort_by`, `sort_dir`, `sort_order`.
@DataClassName('ListRow')
class Lists extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();
  TextColumn get changedAt => text()();
  IntColumn get version => integer().withDefault(const Constant(1))();
  TextColumn get name => text()();
  TextColumn get color => text().nullable()();
  TextColumn get groupId => text().nullable()();
  BoolColumn get isClosed => boolean().withDefault(const Constant(false))();
  BoolColumn get isInbox => boolean().withDefault(const Constant(false))();
  TextColumn get viewMode => text().withDefault(const Constant('list'))();
  IntColumn get smartListMode => integer().withDefault(const Constant(1))();
  TextColumn get groupBy => text().withDefault(const Constant('none'))();
  TextColumn get sortBy => text().withDefault(const Constant('custom'))();
  TextColumn get sortDir => text().withDefault(const Constant('asc'))();
  RealColumn get sortOrder => real().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

/// 00 §2.3 `tasks` — 공통 열(§2.1) + 식별·연결·내용·일정·상태 열 전부.
@DataClassName('TaskRow')
class Tasks extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();
  TextColumn get changedAt => text()();
  IntColumn get version => integer().withDefault(const Constant(1))();
  // 식별·연결
  TextColumn get listId => text()();
  TextColumn get parentId => text().nullable()();
  TextColumn get repeatOriginId => text().nullable()();
  // 내용
  TextColumn get title => text().withDefault(const Constant(''))();
  TextColumn get content => text().withDefault(const Constant(''))();
  TextColumn get kind => text().withDefault(const Constant('text'))();
  TextColumn get tags => text().withDefault(const Constant('[]'))();
  IntColumn get priority => integer().withDefault(const Constant(0))();
  IntColumn get progress => integer().withDefault(const Constant(0))();
  // 일정 (시작·마감은 「벽시계 시각 + time_zone」 한 쌍, 00 §2.3)
  TextColumn get startLocal => text().nullable()();
  TextColumn get dueLocal => text().nullable()();
  TextColumn get timeZone => text().nullable()();
  BoolColumn get isAllDay => boolean().withDefault(const Constant(false))();
  BoolColumn get isFloating => boolean().withDefault(const Constant(false))();
  TextColumn get repeatRule => text().nullable()();
  TextColumn get repeatBasis => text().nullable()();
  TextColumn get repeatFirstDate => text().nullable()();
  TextColumn get exDates => text().withDefault(const Constant('[]'))();
  TextColumn get reminders => text().withDefault(const Constant('[]'))();
  TextColumn get nextOccurrenceAt => text().nullable()();
  // 상태
  TextColumn get status => text().withDefault(const Constant('open'))();
  TextColumn get completedAt => text().nullable()();
  TextColumn get deletedAt => text().nullable()();
  BoolColumn get isCollapsed => boolean().withDefault(const Constant(false))();
  TextColumn get pinnedAt => text().nullable()();
  RealColumn get sortOrder => real().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

/// 쓰기 대기열 (00 §8.1 쓰기, B-flutter §4.3). 순서 번호 `seq` 순서대로 하나씩 서버에 보낸다.
class WriteQueue extends Table {
  IntColumn get seq => integer().autoIncrement()();

  /// `insert_task` 또는 `trash_tasks`.
  TextColumn get kind => text()();

  /// 대상 행 ID 들 (JSON 배열).
  TextColumn get rowIds => text()();

  /// 보낼 내용 (JSON).
  TextColumn get payload => text()();

  /// `pending` 또는 `failed`.
  TextColumn get status => text().withDefault(const Constant('pending'))();

  /// 서버 오류 코드 문자열 (spec §7.1). 실패했을 때만.
  TextColumn get errorCode => text().nullable()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
}

/// 당겨오기 커서 (00 §8.2-1): 테이블(`lists`·`tasks`·`deletions`)별로 마지막으로 받은 `changed_at` 문자열.
class SyncCursors extends Table {
  TextColumn get syncTable => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {syncTable};
}
