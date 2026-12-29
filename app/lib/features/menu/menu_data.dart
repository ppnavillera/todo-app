import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../app/app_time_zones.dart';
import '../../app/screen_strings.dart' as str;
import '../../app/task_actions.dart';
import '../../core/clock/clock.dart';
import '../../core/clock/device_time_zones.dart';
import '../../core/rules/list_rules/list_rules.dart';
import '../../core/rules/policies/policies.dart';
import '../../core/rules/recurrence/repeat_end.dart';
import '../../core/rules/time/wall_clock.dart';
import '../../data/local/local_store.dart';
import '../../data/remote/remote.dart';
import '../../data/schedule/reminder_source.dart';

/// 메뉴 줄에 쓰는 특수 목록 이름 (spec §5.11.12, 캡처 `02-menu`).
const Map<SpecialList, String> menuSmartNames = {
  SpecialList.all: str.smartAllName,
  SpecialList.today: str.smartTodayName,
  SpecialList.tomorrow: str.smartTomorrowName,
  SpecialList.week: str.smartWeekName,
};

/// 로컬 저장소의 `lists`·`list_groups`·`tags`·`pins`·`tasks`·`user_settings` 를 읽어 메뉴 규칙의 입력 [MenuInputs] 로 모은다.
/// 메뉴와 목록 화면이 같이 쓴다 (개수와 화면의 할 일이 같은 데이터에서 나오게). 화면이 보는 상태(고른 줄·펼친 줄)도 여기 둔다 —
/// 서랍이 닫히며 위젯이 없어져도 남는다.
class MenuModel extends ChangeNotifier {
  MenuModel({
    required this.store,
    required this.clock,
    required this.me,
    this.timeZones,
    this.deletes,
  });

  final LocalStore store;
  final Clock clock;

  /// 「오늘」을 정하는 앱 시간대 (00 §8.4). 없으면 시계의 날짜.
  final AppTimeZones? timeZones;

  /// 삭제 대기 중인 할 일을 [inputs] 에서 뺀다 (00 §8.5). 목록·개수·완료 칸이 모두 그 입력에서 나온다.
  final TaskActions? deletes;

  /// 로그인한 사용자 ID (§5.11.2 「사용자 본인 것」).
  final String me;

  static const _tables = [
    'lists',
    'list_groups',
    'tags',
    'pins',
    'tasks',
    'user_settings',
    'checklist_items',
    'sort_orders',
  ];

  final Map<String, List<JsonRow>> _rows = {};
  final List<StreamSubscription<List<JsonRow>>> _subscriptions = [];
  bool _disposed = false;

  /// 여섯 테이블을 모두 한 번 읽었는가 (그 전에는 목록이 비어 보이면 안 된다).
  bool get loaded => _rows.length == _tables.length;

  /// 읽기 스트림이 오류를 냈는가.
  bool hasError = false;

  /// 지금 고른 줄. 기본은 기본함.
  MenuTarget selected = MenuTarget.inbox;

  /// 태그 줄을 펼쳤는가, 펼친 폴더 ID (폴더는 기본이 펼침).
  bool tagsExpanded = false;
  final Set<String> collapsedGroups = {};

  void start() {
    timeZones?.addListener(_changed);
    deletes?.addListener(_changed);
    for (final table in _tables) {
      _subscriptions.add(
        store
            .watchRows(table)
            .listen(
              (rows) {
                _rows[table] = rows;
                _changed();
              },
              onError: (Object _) {
                hasError = true;
                _changed();
              },
            ),
      );
    }
  }

  void _changed() {
    if (_disposed) {
      return;
    }
    _dropMissingSelection();
    notifyListeners();
  }

  /// 고른 줄이 지워지거나 보관됐으면 기본함으로 돌아간다.
  void _dropMissingSelection() {
    if (!loaded) {
      return;
    }
    final input = inputs;
    final t = selected;
    final gone = (t.isList && (input.listById(t.id!)?.isClosed ?? true)) ||
        (t.isGroup && !input.groups.any((g) => g.id == t.id)) ||
        (t.isTag && !input.tags.any((tag) => tag.name == t.id));
    if (gone) {
      selected = MenuTarget.inbox;
    }
  }

  /// 방금 완료한 할 일 ID 들: [completeRefreshDelay](150ms) 동안은 목록·메뉴 개수에서 미완료 줄 그대로(완료 모양)이고,
  /// 지나면 실제 상태로 갱신한다 (spec §5.11.6 [확인]). 가짜 시계 대신 이 모델의 타이머를 쓰므로 위젯 테스트는 `pump(duration)` 으로 센다.
  final Set<String> _held = {};
  final Map<String, Timer> _holdTimers = {};

  /// [ids] 를 [hold] (없으면 150ms, 밀어서 완료하면 420ms) 동안 붙잡는다. 이미 붙잡힌 것은 시간을 새로 센다.
  void holdCompleting(Iterable<String> ids, [Duration? hold]) {
    for (final id in ids) {
      _held.add(id);
      _holdTimers[id]?.cancel();
      _holdTimers[id] = Timer(hold ?? completeRefreshDelay, () {
        _holdTimers.remove(id);
        if (_held.remove(id)) {
          _changed();
        }
      });
    }
    _changed();
  }

  /// 붙잡은 것을 바로 놓는다 (예: 곧바로 되돌렸을 때).
  void releaseHeld(Iterable<String> ids) {
    var any = false;
    for (final id in ids) {
      _holdTimers.remove(id)?.cancel();
      any = _held.remove(id) || any;
    }
    if (any) {
      _changed();
    }
  }

  void select(MenuTarget target) {
    if (selected != target) {
      selected = target;
      notifyListeners();
    }
  }

  void toggleTags() {
    tagsExpanded = !tagsExpanded;
    notifyListeners();
  }

  void toggleGroup(String id) {
    if (!collapsedGroups.remove(id)) {
      collapsedGroups.add(id);
    }
    notifyListeners();
  }

  /// 삭제 대기 중인 것까지 본 부모 (화면에서 뺀 할 일인지 따질 때 쓴다).
  Map<String, String?> get parentIds => {
    for (final row in _rows['tasks'] ?? const <JsonRow>[])
      _text(row['id']): row['parent_id'] as String?,
  };

  /// 지금까지 읽은 값으로 만든 메뉴 규칙 입력. 「오늘 0시」는 앱 시간대의 날짜다 (벽시계 값).
  MenuInputs get inputs {
    final now = clock.now();
    final today =
        timeZones?.today ?? DateTime.utc(now.year, now.month, now.day);
    final zone =
        (timeZones?.zones ??
                deviceTimeZones(null, offsetNow: now.timeZoneOffset))
            .deviceZone;
    // 줄의 ⏰ 는 앞으로 울릴 알림이 있을 때만 (캡처 `46`·`34`). 시각이 지나는 것만으로는 다시 그리지 않는다: 다음에 목록을
    // 만들 때(자료가 바뀜·당겨오기) 사라진다. 「오늘」·날짜 색과 같다.
    bool rings(JsonRow row) =>
        rowHasUpcomingReminder(row, now: now, deviceZone: zone);
    final taskRows = _rows['tasks'] ?? const <JsonRow>[];
    final hidden = deletes?.hiddenAmong(taskRows) ?? const <String>{};
    return MenuInputs(
      lists: [
        for (final row in _rows['lists'] ?? const <JsonRow>[]) listRowOf(row),
      ],
      groups: [
        for (final row in _rows['list_groups'] ?? const <JsonRow>[])
          groupRowOf(row),
      ],
      tags: [for (final row in _rows['tags'] ?? const <JsonRow>[]) _tagOf(row)],
      pins: [for (final row in _rows['pins'] ?? const <JsonRow>[]) _pinOf(row)],
      visibility: _visibilityOf(_rows['user_settings'] ?? const <JsonRow>[]),
      tasks: [
        for (final row in taskRows)
          if (!hidden.contains(row['id']))
            _held.contains(row['id'])
                ? _taskOf(row, rings).heldCompleting()
                : _taskOf(row, rings),
      ],
      checklistItems: [
        for (final row in _rows['checklist_items'] ?? const <JsonRow>[]) _checklistOf(row),
      ],
      sortOrders: _sortOrdersOf(_rows['sort_orders'] ?? const <JsonRow>[]),
      viewSettings: _viewSettingsOf(_rows['user_settings'] ?? const <JsonRow>[]),
      showChecklistItems: showChecklistItemsInSmartLists,
      showCompleted: _showCompletedOf(_rows['user_settings'] ?? const <JsonRow>[]),
      today: today,
      me: me,
    );
  }

  /// 메뉴 한 번을 그리는 데 쓰는 줄들.
  MenuTree tree(MenuInputs input) =>
      buildMenu(input, smartNames: menuSmartNames, inboxName: str.inboxTitle);

  /// 그 줄의 이름 (화면 제목).
  String nameOf(MenuTarget target, MenuInputs input) =>
      menuTargetName(target, input, menuSmartNames, str.inboxTitle);

  @override
  void dispose() {
    _disposed = true;
    timeZones?.removeListener(_changed);
    deletes?.removeListener(_changed);
    for (final timer in _holdTimers.values) {
      timer.cancel();
    }
    _holdTimers.clear();
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    super.dispose();
  }

  // ── 행 → 규칙 값 ──────────────────────────────────────────────────────

  static String _text(Object? value) => value is String ? value : '';

  static double _number(Object? value) => value is num ? value.toDouble() : 0;

  static MenuListRow listRowOf(JsonRow row) => MenuListRow(
    id: _text(row['id']),
    name: _text(row['name']),
    groupId: row['group_id'] as String?,
    isInbox: row['is_inbox'] == true,
    isClosed: row['is_closed'] == true,
    smartListMode: (row['smart_list_mode'] as num?)?.toInt() ?? 1,
    sortOrder: _number(row['sort_order']),
    createdAt: _text(row['created_at']),
    color: row['color'] as String?,
    groupBy: row['group_by'] as String?,
    sortBy: row['sort_by'] as String?,
    sortDir: row['sort_dir'] as String?,
  );

  static MenuGroupRow groupRowOf(JsonRow row) => MenuGroupRow(
    id: _text(row['id']),
    name: _text(row['name']),
    sortOrder: _number(row['sort_order']),
    createdAt: _text(row['created_at']),
  );

  static MenuTagRow _tagOf(JsonRow row) => MenuTagRow(
    id: _text(row['id']),
    name: _text(row['name']),
    sortOrder: _number(row['sort_order']),
    createdAt: _text(row['created_at']),
  );

  static MenuPinRow _pinOf(JsonRow row) => MenuPinRow(
    type: _text(row['type']),
    refId: _text(row['ref_id']),
    position: (row['position'] as num?)?.toInt() ?? 0,
  );

  /// `user_settings.data.smartListVisibility` 의 값들. 행이나 키가 없으면 빈 맵 (모두 보이기, spec §5.11.12).
  static Map<String, String> _visibilityOf(List<JsonRow> rows) {
    for (final row in rows) {
      final data = row['data'];
      final visibility = data is Map ? data['smartListVisibility'] : null;
      if (visibility is Map) {
        return {
          for (final entry in visibility.entries)
            if (entry.key is String && entry.value is String)
              entry.key as String: entry.value as String,
        };
      }
    }
    return const {};
  }

  static DateTime? _wall(Object? value) {
    if (value is! String) {
      return null;
    }
    try {
      return parseWall(value);
    } on FormatException {
      return null;
    }
  }

  static MenuTaskRow _taskOf(JsonRow row, bool Function(JsonRow) rings) {
    final tags = row['tags'];
    return MenuTaskRow(
      id: _text(row['id']),
      listId: _text(row['list_id']),
      title: _text(row['title']),
      parentId: row['parent_id'] as String?,
      isNote: row['kind'] == 'note',
      status: switch (row['status']) {
        'completed' => 2,
        'abandoned' => -1,
        _ => 0,
      },
      deletedAt: row['deleted_at'] is String
          ? DateTime.tryParse(row['deleted_at']! as String)
          : null,
      tags: tags is List
          ? [
              for (final tag in tags)
                if (tag is String) tag,
            ]
          : const [],
      start: _wall(row['start_local']),
      due: _wall(row['due_local']),
      sortOrder: _number(row['sort_order']),
      createdAt: _text(row['created_at']),
      modifiedAt: _text(row['updated_at']),
      createdAtWall: _instantWall(row['created_at']),
      modifiedAtWall: _instantWall(row['updated_at']),
      priority: (row['priority'] as num?)?.toInt() ?? 0,
      isAllDay: row['is_all_day'] == true,
      hasContent: _text(row['content']).isNotEmpty,
      isCollapsed: row['is_collapsed'] == true,
      hasRepeat: _text(row['repeat_rule']).isNotEmpty,
      repeatMark: showsRepeatMark(_text(row['repeat_rule'])),
      hasReminder: rings(row),
      completedAtWall: _instantWall(row['completed_at']),
      pinned: row['pinned_at'] != null,
      isChecklist: row['kind'] == 'checklist',
      progress: (row['progress'] as num?)?.toInt() ?? 0,
    );
  }

  /// 시점 글자(`2026-11-10T08:00:00+00:00`) → 기기 시간대의 벽시계 값. 읽지 못하면 null. (규칙 폴더 밖이라 기기 시간대를 쓴다 — 앱 시간대 = 기기 시간대, Q92.)
  static DateTime? _instantWall(Object? value) {
    if (value is! String) {
      return null;
    }
    final instant = DateTime.tryParse(value);
    if (instant == null) {
      return null;
    }
    final local = instant.toLocal();
    return DateTime.utc(local.year, local.month, local.day, local.hour, local.minute, local.second, local.millisecond);
  }

  static MenuChecklistRow _checklistOf(JsonRow row) => MenuChecklistRow(
    id: _text(row['id']),
    taskId: _text(row['task_id']),
    title: _text(row['title']),
    isChecked: row['is_checked'] == true,
    start: _wall(row['start_local']),
    isAllDay: row['is_all_day'] == true,
    sortOrder: _number(row['sort_order']),
    deleted: row['deleted_at'] != null,
  );

  /// `sort_orders` 행들 → 보기 키 → 할 일 ID → 값.
  static Map<String, Map<String, double>> _sortOrdersOf(List<JsonRow> rows) {
    final result = <String, Map<String, double>>{};
    for (final row in rows) {
      final view = row['view_key'];
      final task = row['task_id'];
      if (view is String && task is String) {
        result.putIfAbsent(view, () => {})[task] = _number(row['sort_order']);
      }
    }
    return result;
  }

  /// `user_settings.data.showCompleted` (완료한 할 일 보이기). 키가 없으면 [defaultShowCompleted].
  static bool _showCompletedOf(List<JsonRow> rows) {
    for (final row in rows) {
      final data = row['data'];
      final value = data is Map ? data['showCompleted'] : null;
      if (value is bool) {
        return value;
      }
    }
    return defaultShowCompleted;
  }

  /// `user_settings.data.listView.views` (보기 키 → `groupBy`·`sortBy`·`sortDir` 글자). 없으면 빈 맵.
  static Map<String, Map<String, String>> _viewSettingsOf(List<JsonRow> rows) {
    for (final row in rows) {
      final data = row['data'];
      final listView = data is Map ? data['listView'] : null;
      final views = listView is Map ? listView['views'] : null;
      if (views is Map) {
        return {
          for (final entry in views.entries)
            if (entry.key is String && entry.value is Map)
              entry.key as String: {
                for (final inner in (entry.value as Map).entries)
                  if (inner.key is String && inner.value is String) inner.key as String: inner.value as String,
              },
        };
      }
    }
    return const {};
  }
}
