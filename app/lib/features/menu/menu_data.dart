import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../app/screen_strings.dart' as str;
import '../../core/clock/clock.dart';
import '../../core/rules/list_rules/list_rules.dart';
import '../../core/rules/time/wall_clock.dart';
import '../../data/local/local_store.dart';
import '../../data/remote/remote.dart';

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
  MenuModel({required this.store, required this.clock, required this.me});

  final LocalStore store;
  final Clock clock;

  /// 로그인한 사용자 ID (§5.11.2 「사용자 본인 것」).
  final String me;

  static const _tables = [
    'lists',
    'list_groups',
    'tags',
    'pins',
    'tasks',
    'user_settings',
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

  /// 지금까지 읽은 값으로 만든 메뉴 규칙 입력. 「오늘 0시」는 시계의 날짜다 (벽시계 값).
  MenuInputs get inputs {
    final now = clock.now();
    final today = DateTime.utc(now.year, now.month, now.day);
    return MenuInputs(
      lists: [
        for (final row in _rows['lists'] ?? const <JsonRow>[]) _listOf(row),
      ],
      groups: [
        for (final row in _rows['list_groups'] ?? const <JsonRow>[])
          _groupOf(row),
      ],
      tags: [for (final row in _rows['tags'] ?? const <JsonRow>[]) _tagOf(row)],
      pins: [for (final row in _rows['pins'] ?? const <JsonRow>[]) _pinOf(row)],
      visibility: _visibilityOf(_rows['user_settings'] ?? const <JsonRow>[]),
      tasks: [
        for (final row in _rows['tasks'] ?? const <JsonRow>[]) _taskOf(row),
      ],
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
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    super.dispose();
  }

  // ── 행 → 규칙 값 ──────────────────────────────────────────────────────

  static String _text(Object? value) => value is String ? value : '';

  static double _number(Object? value) => value is num ? value.toDouble() : 0;

  static MenuListRow _listOf(JsonRow row) => MenuListRow(
    id: _text(row['id']),
    name: _text(row['name']),
    groupId: row['group_id'] as String?,
    isInbox: row['is_inbox'] == true,
    isClosed: row['is_closed'] == true,
    smartListMode: (row['smart_list_mode'] as num?)?.toInt() ?? 1,
    sortOrder: _number(row['sort_order']),
    createdAt: _text(row['created_at']),
  );

  static MenuGroupRow _groupOf(JsonRow row) => MenuGroupRow(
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

  static MenuTaskRow _taskOf(JsonRow row) {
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
    );
  }
}
