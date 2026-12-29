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

// ── 스프린트 3: 00 §2.2 의 나머지 테이블 11개 (`profiles` 는 로컬에 두지 않는다, Q59) ─────────────────
// 열 이름·널 허용은 서버 마이그레이션 `20261109120001_tables.sql` 과 같다. 배열·jsonb 열은 JSON 문자열로 보관한다.
// 서버에 유일 제약이 있는 자연 키(`sort_orders`·`tags`·`user_settings`·`entitlements`)는 로컬에도 유일 인덱스를 둔다 (Q59).

/// 00 §2.2 `checklist_items` (spec §4.6).
class ChecklistItems extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();
  TextColumn get changedAt => text()();
  IntColumn get version => integer().withDefault(const Constant(1))();
  TextColumn get taskId => text()();
  TextColumn get title => text().withDefault(const Constant(''))();
  BoolColumn get isChecked => boolean().withDefault(const Constant(false))();
  RealColumn get sortOrder => real().withDefault(const Constant(0))();
  BoolColumn get isAllDay => boolean().withDefault(const Constant(false))();
  TextColumn get startLocal => text().nullable()();
  TextColumn get timeZone => text().nullable()();
  TextColumn get completedAt => text().nullable()();
  TextColumn get deletedAt => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 00 §2.2 `attachments` (spec §4.7). 다운로드 주소는 저장하지 않는다.
class Attachments extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();
  TextColumn get changedAt => text()();
  IntColumn get version => integer().withDefault(const Constant(1))();
  TextColumn get taskId => text()();
  TextColumn get fileName => text()();
  TextColumn get mimeType => text().nullable()();
  IntColumn get size => integer().nullable()();
  TextColumn get description => text().nullable()();
  TextColumn get storagePath => text().nullable()();
  TextColumn get deletedAt => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 00 §2.2 `focus_records` (spec §4.8). `duration_ms` 는 서버가 계산한 값을 그대로 보관한다 (로컬에서 계산하지 않는다).
class FocusRecords extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();
  TextColumn get changedAt => text()();
  IntColumn get version => integer().withDefault(const Constant(1))();
  TextColumn get taskId => text().nullable()();
  TextColumn get type => text()();
  TextColumn get startAt => text()();
  TextColumn get endAt => text()();
  IntColumn get pausedMs => integer().withDefault(const Constant(0))();
  IntColumn get adjustMs => integer().nullable()();
  TextColumn get note => text().withDefault(const Constant(''))();
  IntColumn get pomoState => integer().nullable()();
  IntColumn get state => integer().withDefault(const Constant(0))();
  IntColumn get durationMs => integer().nullable()();
  TextColumn get deletedAt => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 00 §2.2 `focus_segments` (spec §4.9).
class FocusSegments extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();
  TextColumn get changedAt => text()();
  IntColumn get version => integer().withDefault(const Constant(1))();
  TextColumn get recordId => text()();
  TextColumn get startAt => text()();
  TextColumn get endAt => text()();
  TextColumn get taskId => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 00 §2.2 `sort_orders` (spec §4.10). 키 = (`user_id`, `view_key`, `task_id`) → 로컬은 사용자별 DB 라 (`view_key`, `task_id`) 유일 (Q59).
class SortOrders extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();
  TextColumn get changedAt => text()();
  IntColumn get version => integer().withDefault(const Constant(1))();
  TextColumn get viewKey => text()();
  TextColumn get taskId => text()();
  RealColumn get sortOrder => real().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<Set<Column>> get uniqueKeys => [
        {viewKey, taskId},
      ];
}

/// 00 §2.2 `pins` (spec §4.11).
class Pins extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();
  TextColumn get changedAt => text()();
  IntColumn get version => integer().withDefault(const Constant(1))();
  IntColumn get position => integer().withDefault(const Constant(0))();
  TextColumn get type => text()();
  TextColumn get refId => text()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 00 §2.2 `tags` (spec §4.4). 키 = (`user_id`, 이름을 소문자로 바꾼 값) → 로컬은 `lower(name)` 유일 인덱스 (Q59, `AppDatabase` 가 만든다).
class Tags extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();
  TextColumn get changedAt => text()();
  IntColumn get version => integer().withDefault(const Constant(1))();
  TextColumn get name => text()();
  TextColumn get color => text().nullable()();
  RealColumn get sortOrder => real().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

/// 00 §2.2 `list_groups` (spec §4.3).
class ListGroups extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();
  TextColumn get changedAt => text()();
  IntColumn get version => integer().withDefault(const Constant(1))();
  TextColumn get name => text()();
  RealColumn get sortOrder => real().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

/// 00 §2.2 `user_settings` (spec §4.12). 사용자당 한 행 → 로컬은 `user_id` 유일 (Q59). `data`(jsonb)는 JSON 문자열.
class UserSettings extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();
  TextColumn get changedAt => text()();
  IntColumn get version => integer().withDefault(const Constant(1))();
  TextColumn get data => text().withDefault(const Constant('{}'))();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<Set<Column>> get uniqueKeys => [
        {userId},
      ];
}

/// 00 §2.2 `entitlements` (spec §4.1). 읽기 사본(로컬에서 쓰지 않는다). 사용자당 한 행 → `user_id` 유일 (Q59).
class Entitlements extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();
  TextColumn get changedAt => text()();
  IntColumn get version => integer().withDefault(const Constant(1))();
  TextColumn get plan => text().withDefault(const Constant('free'))();
  TextColumn get proExpiresAt => text().nullable()();
  TextColumn get monthGridTrialEndsAt => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<Set<Column>> get uniqueKeys => [
        {userId},
      ];
}

/// 00 §2.2 `plan_limits` (spec §4.1). 읽기 사본. `id`·`user_id` 가 없고 키가 `plan` 이다 (Q22, Q59).
class PlanLimits extends Table {
  TextColumn get plan => text()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();
  TextColumn get changedAt => text()();
  IntColumn get version => integer().withDefault(const Constant(1))();
  IntColumn get maxLists => integer()();
  IntColumn get maxTasksPerList => integer()();
  IntColumn get maxChecklistItems => integer()();
  IntColumn get maxUploadsPerDay => integer()();
  IntColumn get maxReminders => integer()();
  IntColumn get maxAttachments => integer()();
  IntColumn get maxSubtaskDepth => integer()();
  IntColumn get maxAttachmentBytes => integer().nullable()();
  TextColumn get allowedAttachmentMime => text().nullable()();

  @override
  Set<Column> get primaryKey => {plan};
}

/// 쓰기 대기열 (00 §8.1 쓰기, B-flutter §4.3). 순서 번호 `seq` 순서대로 하나씩 서버에 보낸다.
class WriteQueue extends Table {
  IntColumn get seq => integer().autoIncrement()();

  /// 항목 종류 (`local_store.dart` 의 `queue…` 상수).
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

/// 당겨오기 커서 (00 §8.2-1): 테이블(당겨오는 14개, `table_keys.dart`)별로 마지막으로 받은 `changed_at` 문자열.
class SyncCursors extends Table {
  TextColumn get syncTable => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {syncTable};
}

/// 기기에만 두는 값 (키, 값) — B-flutter §9.1 이 허용하는 기기 전용 표 (5C 계약 D-카). 서버에 없고 당겨오거나 보내지 않는다.
/// DB 는 사용자마다 따로라 값도 계정마다다.
class DeviceValues extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}
