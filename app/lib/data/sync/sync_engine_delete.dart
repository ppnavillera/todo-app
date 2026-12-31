part of 'sync_engine.dart';

/// 삭제 (spec §5.11.7, 00 §8.5, 6A D3·D6~D8·D21).
///
/// [SyncEngineDelete.planDelete] 는 아무것도 쓰지 않고 지울 행과 그때의 version 을 담는다. 대기하는 동안 내 쓰기가 올린
/// version 만 이어 받는다(`_bumpLaterTrash`). [SyncEngineDelete.confirmDelete] 가 로컬에 반영하고 R4 하나를 대기열에 넣는다.

/// 휴지통 보내기 항목의 로컬 표시: 행 → 고른 뿌리, 충돌로 한 번 다시 보냄.
const String _rootsKey = 'roots';
const String _trashRetriedKey = 'trash_retried';

/// 지울 때 내 글 수정이 남의 글을 가리고 있던 행: R4 가 들어가면 한 번 알린다 (Q222).
const String _unseenKey = 'unseen';

/// 확정 때 떼어 낸 남은 하위 → 원래 부모. 삭제가 취소되면 돌려놓는다.
const String _detachedKey = 'detached';

/// 대기 중인 삭제의 version 을 두는 저장 전 글 줄의 앞머리. 같은 저장소를 쓰는 다른 엔진(웹 탭)의 내 쓰기도 올려 준다.
const String _planPrefix = 'delete-plan:';

/// 대기 중인 삭제의 기대 version 과 가림 표시. 메모리의 [DeletePlan] 과 저장소의 줄이 같은 규칙으로 올라간다.
bool _raisePlan(
  Map<String, int> versions,
  Set<String> hidden,
  Set<String> unseen,
  String id, {
  required int from,
  required int to,
  required bool shownOnly,
}) {
  // 이미 당겨와 그 version 인데 그것이 늦게 답이 온 내 쓰기다: 남의 것을 가린 것이 아니었다.
  if (!shownOnly && versions[id] == to) {
    final was = hidden.remove(id);
    return unseen.remove(id) || was;
  }
  if (versions[id] == from && !(shownOnly && hidden.contains(id))) {
    versions[id] = to;
    return true;
  }
  return false;
}

/// 아직 확정하지 않은 삭제 하나.
class DeletePlan {
  DeletePlan._({
    required this.selectedIds,
    required Map<String, String> rootOf,
    required Map<String, int> versions,
    required Set<String> hidden,
    required Set<String> unseen,
    required String rowKey,
  }) : _rowKey = rowKey,
       _rootOf = rootOf,
       _versions = versions,
       _hidden = hidden,
       _unseen = unseen;

  /// 사람이 고른 것 (자손 제외).
  final List<String> selectedIds;

  /// 지울 행 → 그 행이 속한 고른 뿌리.
  final Map<String, String> _rootOf;

  /// 지울 때의 version (D6). 확정할 때 로컬에서 새로 읽지 않는다.
  final Map<String, int> _versions;

  /// 지울 때 화면이 남의 쓰기를 가리고 있던 행: 함께 닫은 version 을 올려 주지 않는다 (`shownOnly`).
  final Set<String> _hidden;

  /// 그 가운데 가린 것이 글일 수 있는 행 (Q222).
  final Set<String> _unseen;

  /// 저장소의 줄 ([_planPrefix]).
  final String _rowKey;

  Future<void>? _confirming;
  String? _journalKey;

  /// 감출 행 (자손까지).
  Set<String> get rowIds => _rootOf.keys.toSet();

  Map<String, int> get expectedVersions => Map.unmodifiable(_versions);

  Map<String, Object?> _toJson() => {
    'selected': selectedIds,
    'roots': _rootOf,
    'versions': _versions,
    'hidden': _hidden.toList(),
    'unseen': _unseen.toList(),
    'row': _rowKey,
  };

  Map<String, Object?> _state() => {
    'versions': _versions,
    'hidden': _hidden.toList(),
    'unseen': _unseen.toList(),
  };

  void _takeState(Map<String, Object?> state) {
    _versions
      ..clear()
      ..addAll({
        for (final MapEntry(:key, :value)
            in (state['versions']! as Map).entries)
          key as String: (value as num).toInt(),
      });
    _hidden
      ..clear()
      ..addAll((state['hidden']! as List).cast<String>());
    _unseen
      ..clear()
      ..addAll((state['unseen']! as List).cast<String>());
  }

  static DeletePlan _fromJson(Map<String, Object?> json) => DeletePlan._(
    selectedIds: (json['selected']! as List).cast<String>().toList(),
    rootOf: Map<String, String>.from(json['roots']! as Map),
    versions: {
      for (final MapEntry(:key, :value) in (json['versions']! as Map).entries)
        key as String: (value as num).toInt(),
    },
    hidden: (json['hidden']! as List).cast<String>().toSet(),
    unseen: (json['unseen']! as List).cast<String>().toSet(),
    rowKey: (json['row'] as String?) ?? _planPrefix,
  );
}

extension SyncEngineDelete on SyncEngine {
  /// [ids] 와 그 자손을 지울 준비를 한다. 아무것도 저장하지 않는다. 지울 것이 없으면 null.
  Future<DeletePlan?> planDelete(Iterable<String> ids) =>
      _planDelete(ids, stored: true);

  /// 저장소의 줄 열쇠: `delete-plan:<페이지>|<임의>`. 페이지는 시작할 때 주인 없는 줄을 가리는 데 쓴다.
  String _newPlanKey() =>
      '$_planPrefix${_deleteJournal?.pageId ?? ''}|${Random().nextInt(0x100000000)}';

  /// [stored] 가 거짓이면 저장소의 줄을 두지 않는다: 바로 확정하는 삭제는 다른 엔진이 끼어들 대기가 없다.
  Future<DeletePlan?> _planDelete(
    Iterable<String> ids, {
    required bool stored,
  }) async {
    final plan = await _store.transaction(() async {
      final kept = await _unsavedTaskIds();
      final entries = await _store.queueEntries();
      final rows = await _store.allRows('tasks');
      final byId = {for (final row in rows) row['id']! as String: row};
      final trashed = _trashedIds(rows, entries);
      final selected = [
        for (final id in {...ids})
          if (byId[id] != null && !trashed.contains(id)) id,
      ];
      if (selected.isEmpty) {
        return null;
      }
      final tree = deleteTreeOf(
        selected,
        _links(rows),
        kept: kept,
        trashed: trashed,
      );
      final rowIds = {
        ...tree.rowIds,
        // 서버에 없는 할 일을 고른 것은 남은 하위까지 함께 지운다 (`_deleteKept`).
        for (final id in selected)
          if (kept.contains(id)) ..._subtree(id, rows, await _queuedTaskIds()),
      };
      final rootOf = <String, String>{};
      for (final id in rowIds) {
        var root = id;
        final seen = <String>{};
        for (
          var at = byId[id]?['parent_id'];
          at is String && seen.add(at);
          at = byId[at]?['parent_id']
        ) {
          if (selected.contains(at)) {
            root = at;
          }
        }
        rootOf[id] = root;
      }
      final hidden = {
        for (final id in rowIds)
          if (byId[id] != null && _masks(entries, id, _versionOf(byId[id]!)))
            id,
      };
      final plan = DeletePlan._(
        rowKey: _newPlanKey(),
        selectedIds: selected,
        rootOf: rootOf,
        versions: {
          for (final id in rowIds)
            if (byId[id] != null) id: _versionOf(byId[id]!),
        },
        hidden: hidden,
        unseen: {
          for (final id in hidden)
            if (_masks(entries.where(_writesText), id, _versionOf(byId[id]!)))
              id,
        },
      );
      if (stored) {
        await _store.applyDrafts(put: {plan._rowKey: plan._state()});
      }
      return plan;
    });
    if (plan != null) {
      _heldDeletes.add(plan);
    }
    return plan;
  }

  /// ↶: 할 일은 아직 아무것도 바꾸지 않았으므로 버리기만 한다. 확정이 이미 시작됐거나 끝났으면 못 막으므로 false.
  bool discardDelete(DeletePlan plan) {
    if (plan._confirming != null || !_heldDeletes.remove(plan)) {
      return false;
    }
    // 앞선 확정이 실패하고 남긴 동기 기록: 두면 다음 실행이 지운다.
    final key = plan._journalKey;
    if (key != null) {
      _deleteJournal?.remove(key);
    }
    // 그사이 DB 가 닫혔으면 줄은 다음 시작([replayDeletes])이 치운다.
    unawaited(
      Future<void>.sync(
        () => _store.applyDrafts(remove: [plan._rowKey]),
      ).catchError((Object _) {}),
    );
    return true;
  }

  /// 삭제를 확정한다. 두 번 불러도 한 번만 반영한다. 실패하면 [plan] 은 남아 다시 부를 수 있다.
  Future<void> confirmDelete(DeletePlan plan) {
    final running = plan._confirming;
    if (running != null) {
      return running;
    }
    if (!_heldDeletes.contains(plan)) {
      return Future.value();
    }
    // 첫 await 전에 적는다: 탭이 닫혀도 남는다 (D21).
    if (_store.isPersistent) {
      plan._journalKey ??= _deleteJournal?.write(plan._toJson());
    }
    return plan._confirming = _confirmPlan(plan).then(
      (_) {
        _heldDeletes.remove(plan);
        final key = plan._journalKey;
        if (key != null) {
          _deleteJournal?.remove(key);
        }
      },
      onError: (Object error, StackTrace stack) {
        plan._confirming = null;
        Error.throwWithStackTrace(error, stack);
      },
    );
  }

  /// 로그아웃·계정 전환·세션 끝 (결A12, D5): 대기 중인 삭제를 모두 확정한다. 하나가 실패해도 나머지는 하고, 실패한 것은
  /// 버린다 ([replayDeletes] 와 같은 까닭). **앱은 부르지 않는다**: 세션은 ↶ 대기열(`TaskActions.confirmAll`)로 확정한다. 엔진만
  /// 쓰는 시험(기기 둘)이 쓴다.
  Future<void> confirmHeldDeletes() async {
    Object? failure;
    StackTrace? trace;
    for (final plan in List.of(_heldDeletes)) {
      try {
        await confirmDelete(plan);
      } catch (error, stack) {
        discardDelete(plan);
        failure ??= error;
        trace ??= stack;
      }
    }
    if (failure != null) {
      Error.throwWithStackTrace(failure, trace!);
    }
  }

  /// 앞 실행이 확정하다 만 삭제를 적어 둔 version 으로 다시 넣는다 (D21). 이미 지워졌거나 대기열에 있으면 건너뛴다.
  /// **첫 보내기·당겨오기([SyncEngine.start])보다 먼저 부른다**: 앞의 저장이 먼저 나가면 version 이 어긋나 삭제가 취소된다.
  /// 도는 동안 화면이 부르는 당겨오기·보내기는 지나친다. 하나를 넣지 못해도 나머지는 넣고, 못 넣은 것은
  /// 버린다: 할 일을 계속 쓰던 뒤에 안내 없이 휴지통으로 보내지 않는다.
  Future<void> replayDeletes() async {
    final journal = _deleteJournal;
    var replayed = false;
    // 첫 await 전에 켠다: 부른 직후 화면이 당겨오기를 부른다.
    _replaying = true;
    try {
      await _store.ensureOpen(); // 메모리 DB 인지는 열린 뒤에 정해진다
      if (!_store.isPersistent) {
        return;
      }
      for (final record in journal?.leftovers() ?? const <DeleteRecord>[]) {
        DeletePlan? failed;
        try {
          await journal!.whenGone(record.pageId, () async {
            final DeletePlan plan;
            try {
              plan = DeletePlan._fromJson(record.value);
            } on Object {
              journal.remove(record.key);
              return;
            }
            plan._journalKey = record.key;
            _heldDeletes.add(plan);
            replayed = true;
            failed = plan;
            await confirmDelete(plan);
            failed = null;
          });
        } on Object {
          if (failed case final plan?) {
            discardDelete(plan); // 기록과 대기 줄도 지운다
          }
        }
      }
      await _removeOrphanPlanRows();
    } finally {
      _replaying = false;
      if (replayed) {
        _afterWrite();
      }
    }
  }

  /// 주인(대기를 쥔 엔진)이 없는 대기 줄을 치운다. 살아 있는 다른 탭의 것은 둔다.
  Future<void> _removeOrphanPlanRows() async {
    final held = {for (final plan in _heldDeletes) plan._rowKey};
    for (final key in (await _planRows()).keys) {
      if (held.contains(key)) {
        continue;
      }
      final owner = key.substring(_planPrefix.length).split('|').first;
      Future<void> remove() => _store.applyDrafts(remove: [key]);
      final journal = _deleteJournal;
      if (journal == null || owner.isEmpty || owner == journal.pageId) {
        await remove();
      } else {
        await journal.whenGone(owner, remove);
      }
    }
  }

  /// 「안내 끔」 삭제 (§5.11.7, U14): 대기 없이 휴지통도 거치지 않는 R6. 부르는 화면은 없다 ([미확인]).
  Future<void> deleteWithoutUndo(Iterable<String> ids) async {
    final kept = await _unsavedTaskIds();
    for (final id in ids) {
      if (kept.contains(id)) {
        await _deleteKept(id);
      }
    }
    var queued = false;
    await _store.transaction(() async {
      final rows = await _store.allRows('tasks');
      final known = {for (final row in rows) row['id']};
      final tree = deleteTreeOf(
        [
          for (final id in ids)
            if (!kept.contains(id) && known.contains(id)) id,
        ],
        _links(rows),
        kept: await _unsavedTaskIds(),
      );
      if (tree.rowIds.isEmpty) {
        return;
      }
      await _detach(rows, tree.detach);
      _deletedHere.addAll(tree.rowIds);
      await _applyRpcInTransaction(
        Rpc.purgeTasks(taskIds: tree.rowIds, skipTrash: true),
        targetTable: 'tasks',
        targetId: tree.rowIds.first,
        effect: LocalEffect(
          deletes: [for (final id in tree.rowIds) (table: 'tasks', id: id)],
        ),
      );
      queued = true;
    });
    if (queued) {
      _afterWrite();
    }
  }

  /// 제목·본문을 바꾸는 보류 수정인가.
  static bool _writesText(QueueEntry entry) =>
      entry.kind == queueUpdateRow &&
      switch (entry.payload['changes']) {
        final Map<dynamic, dynamic> changes =>
          changes.containsKey('title') || changes.containsKey('content'),
        _ => false,
      };

  Iterable<({String id, String? parentId})> _links(List<JsonRow> rows) => [
    for (final row in rows)
      (id: row['id']! as String, parentId: row['parent_id'] as String?),
  ];

  /// 휴지통이거나 보낼 삭제에 든 할 일.
  Set<String> _trashedIds(List<JsonRow> rows, List<QueueEntry> entries) => {
    for (final row in rows)
      if (row['deleted_at'] != null) row['id']! as String,
    for (final entry in entries)
      if (entry.isPending && entry.kind == queueTrashTasks)
        ...(entry.payload['task_ids']! as List).cast<String>(),
  };

  /// 저장된 적 없는 하위는 지우지 않고 부모 연결만 끊는다 (3C X9).
  Future<Map<String, String>> _detach(
    List<JsonRow> rows,
    List<String> ids,
  ) async {
    final parents = <String, String>{};
    for (final row in rows) {
      if (ids.contains(row['id'])) {
        if (row['parent_id'] case final String parent) {
          parents[row['id']! as String] = parent;
        }
        await _store.putRow('tasks', {...row, 'parent_id': null});
      }
    }
    return parents;
  }

  /// 삭제가 취소됐다: 살아 있는 부모 밑에서 떼어 낸 남은 하위를 돌려놓는다 (트랜잭션 안에서 부른다).
  Future<void> _reattach(JsonRow payload) async {
    for (final MapEntry(key: child, value: parent)
        in ((payload[_detachedKey] as Map?) ?? const {}).entries) {
      final row = await _store.getRow('tasks', child as String);
      final home = await _store.getRow('tasks', parent as String);
      if (row != null &&
          row['parent_id'] == null &&
          home != null &&
          home['deleted_at'] == null) {
        await _store.putRow('tasks', {...row, 'parent_id': parent});
      }
    }
  }

  Future<Map<String, JsonRow>> _planRows() async => {
    for (final MapEntry(:key, :value) in (await _store.drafts()).entries)
      if (key.startsWith(_planPrefix)) key: value,
  };

  /// 행이 안 읽히는 [missing] 을 빼도 되는가. 세션에 행이 안 보이는 것과 가른다 (00 §8.3): 세션을 확인하지 못하면 항목을 두고
  /// 다시 보낸다. 돌려주는 것은 삭제 기록도 없고 다시 읽어도 없는 것이다: 빼되 저장 못 함을 알린다.
  Future<Set<String>> _confirmPurged(Set<String> missing) async {
    if (missing.isEmpty) {
      return const {};
    }
    if (!await _confirmSession()) {
      throw const RemoteException.network('unconfirmed purge');
    }
    final unknown = <String>{};
    for (final id in missing) {
      if (await _remote.hasDeletion('tasks', id)) {
        continue;
      }
      if (await _remote.fetchRow('tasks', id) != null) {
        throw const RemoteException.network('row reappeared');
      }
      unknown.add(id);
    }
    return unknown;
  }

  void _noticeUnknown(Set<String> unknown) {
    if (unknown.isNotEmpty) {
      _notice(
        SyncNoticeKind.saveFailed,
        table: 'tasks',
        rowId: unknown.first,
        code: 'NOT_FOUND',
      );
    }
  }

  /// 지우면서 못 본 남의 글이 휴지통에 갔다: 한 번 알린다 (Q222). [among] 이 있으면 그 안의 것만. 알렸으면 true.
  bool _noticeUnseen(JsonRow payload, [Set<String>? among]) {
    for (final id in (payload[_unseenKey] as List?) ?? const []) {
      if (among == null || among.contains(id)) {
        _notice(
          SyncNoticeKind.changedElsewhere,
          table: 'tasks',
          rowId: id as String,
        );
        return true;
      }
    }
    return false;
  }

  Future<void> _confirmPlan(DeletePlan plan) async {
    // 확정하는 순간에 다시 판정한다 (D7): 서버에 없는 것을 고른 것은 로컬에서 지운다.
    final keptNow = await _unsavedTaskIds();
    for (final id in plan.selectedIds) {
      if (keptNow.contains(id)) {
        await _deleteKept(id);
      }
    }
    var queued = false;
    final blocked = <String>{};
    await _store.transaction(() async {
      final state = (await _planRows())[plan._rowKey];
      if (state != null) {
        plan._takeState(state);
      }
      final kept = await _unsavedTaskIds();
      final rows = await _store.allRows('tasks');
      final byId = {for (final row in rows) row['id']! as String: row};
      final trashed = _trashedIds(rows, await _store.queueEntries());
      // 준비 때 없던 자손(남이 만들었거나 옮겨 온 것)은 서버의 R4 가 함께 지운다: 그 뿌리는 지우지 않는다.
      final mine = await _queuedTaskIds();
      for (final row in rows) {
        final id = row['id']! as String;
        if (plan._rootOf.containsKey(id) ||
            kept.contains(id) ||
            mine.contains(id) ||
            trashed.contains(id)) {
          continue;
        }
        final seen = <String>{};
        for (
          var at = row['parent_id'];
          at is String && !kept.contains(at) && seen.add(at);
          at = byId[at]?['parent_id']
        ) {
          if (plan.selectedIds.contains(at)) {
            blocked.add(at);
          }
        }
      }
      final tree = deleteTreeOf(
        [
          for (final id in plan.selectedIds)
            if (!kept.contains(id) && !blocked.contains(id)) id,
        ],
        _links(rows),
        kept: kept,
        trashed: trashed,
      );
      final ids = [
        for (final id in tree.rowIds)
          if (byId[id] != null &&
              plan._rootOf.containsKey(id) &&
              !blocked.contains(plan._rootOf[id]))
            id,
      ];
      final detached = await _detach(rows, [
        for (final id in tree.detach)
          if (plan._rootOf.containsKey(byId[id]?['parent_id'])) id,
      ]);
      if (state != null) {
        await _store.applyDrafts(remove: [plan._rowKey]);
      }
      if (ids.isEmpty) {
        return;
      }
      _deletedHere.addAll(ids);
      final now = _nowText();
      for (final id in ids) {
        final row = await _store.getRow('tasks', id);
        await _store.putRow('tasks', {...row!, 'deleted_at': now});
      }
      final hidden = [
        for (final id in ids)
          if (plan._hidden.contains(id)) id,
      ];
      final unseen = [
        for (final id in ids)
          if (plan._unseen.contains(id)) id,
      ];
      await _store.enqueue(
        kind: queueTrashTasks,
        rowIds: ids,
        payload: {
          'task_ids': ids,
          'expected_versions': {
            for (final id in ids)
              if (plan._versions[id] case final int version) id: version,
          },
          _rootsKey: {for (final id in ids) id: plan._rootOf[id]},
          if (hidden.isNotEmpty) _hiddenKey: hidden,
          if (unseen.isNotEmpty) _unseenKey: unseen,
          if (detached.isNotEmpty) _detachedKey: detached,
          'target': {'table': 'tasks', 'id': ids.first},
          'effect': {
            'inserted': <Object?>[],
            'changed': [
              for (final id in ids) {'table': 'tasks', 'id': id},
            ],
            'deleted': <Object?>[],
          },
          'goal': const RpcGoal.deletedAtSet().toJson(),
        },
      );
      queued = true;
    });
    if (blocked.isNotEmpty) {
      _notice(
        SyncNoticeKind.changedElsewhere,
        table: 'tasks',
        rowId: blocked.first,
      );
    }
    if (queued) {
      _afterWrite();
    }
  }

  /// R4 를 보낸다. 일부만 충돌하거나 이미 없으면 그것만 빼고 나머지를 다시 보낸다 (D8).
  Future<void> _sendTrash(QueueEntry first, String? mark) async {
    var entry = first;
    var since = mark;
    while (true) {
      // 대기열에 넣은 뒤 당겨온 남의 하위는 서버의 R4 가 함께 지운다: 확정 때와 같이 그 뿌리를 뺀다.
      final strays = await _rootsWithNewDescendants(entry);
      if (strays.isNotEmpty) {
        final rest = await _excludeStrays(entry, strays, since);
        if (rest == null) {
          return;
        }
        entry = rest;
        since = await _deletionsMark();
        continue;
      }
      final ids = (entry.payload['task_ids']! as List).cast<String>();
      try {
        await _remote.trashTasks(
          taskIds: ids,
          expectedVersions: {
            for (final MapEntry(:key, :value)
                in (entry.payload['expected_versions']! as Map).entries)
              key as String: (value as num).toInt(),
          },
        );
        _noticeUnseen(entry.payload);
        return;
      } on RemoteException catch (e) {
        final QueueEntry? next;
        if (e.message.trim() == 'NOT_FOUND') {
          next = await _dropPurged(entry, e);
        } else if (_isVersionConflict(e)) {
          next = await _handleTrashConflict(entry, e, since);
        } else {
          rethrow;
        }
        if (next == null) {
          return;
        }
        entry = next;
        since = await _deletionsMark();
      }
    }
  }

  /// 항목에 없는 살아 있는 자손(남은 것·보낼 넣기 제외)이 있는 뿌리. 로컬은 낡은 당겨오기로 방금 지운 것이 살아 보일 수
  /// 있어, 찾은 것은 서버에서도 살아 있을 때만 센다. 보류 중인 다른 휴지통 항목에 든 하위는 서버에서 살아 있고 version 이
  /// 그 항목의 기대값과 다를 때만 센다: 같으면 지우기로 하며 본 그대로라 함께 지워져도 된다.
  Future<Set<String>> _rootsWithNewDescendants(QueueEntry entry) async {
    final candidates = await _localNewDescendants(entry);
    final found = <String>{};
    for (final (:id, :parentId, :root, :expected) in candidates) {
      final server = await _remote.fetchRow('tasks', id);
      if (server != null &&
          server['deleted_at'] == null &&
          server['parent_id'] == parentId &&
          !expected.contains(server['version'])) {
        found.add(root);
      }
    }
    return found;
  }

  /// 로컬의 `deleted_at` 은 서버의 삭제가 아닐 수 있다: 뒤에 선 휴지통 항목(다른 탭의 것도)이 입힌 것은 건너뛰지 않는다.
  /// `expected` 는 그런 항목들이 그 행에 건 기대 version 이다.
  Future<
    List<({String id, Object? parentId, String root, Set<Object?> expected})>
  >
  _localNewDescendants(QueueEntry entry) => _store.transaction(() async {
    final ids = (entry.payload['task_ids']! as List).cast<String>().toSet();
    final roots = (entry.payload[_rootsKey] as Map?) ?? const {};
    final skip = {...await _unsavedTaskIds(), ...await _queuedTaskIds()};
    final queued = <String, Set<Object?>>{};
    for (final other in await _store.queueEntries()) {
      if (other.seq != entry.seq &&
          other.isPending &&
          other.kind == queueTrashTasks) {
        final versions = other.payload['expected_versions']! as Map;
        for (final id in (other.payload['task_ids']! as List).cast<String>()) {
          (queued[id] ??= {}).add(versions[id]);
        }
      }
    }
    final rows = await _store.allRows('tasks');
    final byId = {for (final row in rows) row['id']! as String: row};
    final found =
        <({String id, Object? parentId, String root, Set<Object?> expected})>[];
    for (final row in rows) {
      final id = row['id']! as String;
      if (ids.contains(id) ||
          skip.contains(id) ||
          (row['deleted_at'] != null && !queued.containsKey(id))) {
        continue;
      }
      final seen = <String>{};
      for (
        var at = row['parent_id'];
        at is String && !skip.contains(at) && seen.add(at);
        at = byId[at]?['parent_id']
      ) {
        if (ids.contains(at)) {
          found.add((
            id: id,
            parentId: row['parent_id'],
            root: (roots[at] ?? at) as String,
            expected: queued[id] ?? const {},
          ));
        }
      }
    }
    return found;
  });

  Future<QueueEntry?> _excludeStrays(
    QueueEntry entry,
    Set<String> badRoots,
    String? mark,
  ) async {
    final roots = (entry.payload[_rootsKey] as Map?) ?? const {};
    final server = <String, JsonRow?>{
      for (final id in (entry.payload['task_ids']! as List).cast<String>())
        if (badRoots.contains(roots[id] ?? id))
          id: await _remote.fetchRow('tasks', id),
    };
    final gone = {
      for (final MapEntry(:key, :value) in server.entries)
        if (value == null) key,
    };
    final unknown = await _confirmPurged(gone);
    final next = await _excludeFromTrash(
      entry,
      server: server,
      gone: gone,
      done: const {},
      badRoots: badRoots,
      mark: mark,
    );
    _noticeUnknown(unknown);
    return next;
  }

  /// 서버에서 영구 삭제된 것을 빼고 남은 항목을 돌려준다. 뺄 것이 없으면 [error] 를 그대로 던진다.
  Future<QueueEntry?> _dropPurged(
    QueueEntry entry,
    RemoteException error,
  ) async {
    final gone = <String>{
      for (final id in (entry.payload['task_ids']! as List).cast<String>())
        if (await _remote.fetchRow('tasks', id) == null) id,
    };
    if (gone.isEmpty) {
      throw error;
    }
    final unknown = await _confirmPurged(gone);
    final next = _withoutTrashIds(entry, gone);
    await _store.transaction(() async {
      await _writeTrashEntry(next, entry.seq);
      await _removeLocalTasks(gone);
    });
    _noticeUnknown(unknown);
    return next;
  }

  Future<QueueEntry?> _handleTrashConflict(
    QueueEntry entry,
    RemoteException e,
    String? mark,
  ) async {
    final ids = (entry.payload['task_ids']! as List).cast<String>();
    final versions = entry.payload['expected_versions']! as Map;
    final roots = (entry.payload[_rootsKey] as Map?) ?? const {};
    final details = serverRowOf(e);
    final server = <String, JsonRow?>{
      for (final id in ids)
        id: details != null && details['id'] == id
            ? details
            : await _remote.fetchRow('tasks', id),
    };
    final gone = {
      for (final id in ids)
        if (server[id] == null) id,
    };
    final done = {
      for (final id in ids)
        if (server[id]?['deleted_at'] != null) id,
    };
    final bad = {
      for (final id in ids)
        if (server[id] != null &&
            !done.contains(id) &&
            versions[id] != null &&
            server[id]!['version'] != versions[id])
          id,
    };
    final unknown = await _confirmPurged(gone);
    // 모두 목표 상태(응답만 잃음)이거나, 가릴 수 없거나, 다시 보낸 것이 또 충돌했다: 항목 전체를 판정한다.
    if (done.length == ids.length ||
        (gone.isEmpty && done.isEmpty && bad.isEmpty) ||
        (bad.isNotEmpty && entry.payload[_trashRetriedKey] == true)) {
      await _handleRpcConflict(entry, e, mark);
      // 모두 휴지통이면 충돌 안내가 없다.
      if (done.length == ids.length) {
        _noticeUnseen(entry.payload, done);
      }
      return null;
    }
    final badRoots = {for (final id in bad) roots[id] ?? id};
    // 충돌한 것을 남이 다른 것 밑으로 옮겼으면 그 위를 지우는 것이 함께 지운다: 위의 뿌리도 뺀다.
    for (final id in bad) {
      final seen = <String>{};
      for (
        var at = server[id]!['parent_id'];
        at is String && seen.add(at);
        at = (server[at] ?? await _remote.fetchRow('tasks', at))?['parent_id']
      ) {
        if (ids.contains(at)) {
          badRoots.add(roots[at] ?? at);
        }
      }
    }
    final next = await _excludeFromTrash(
      entry,
      server: server,
      gone: gone,
      done: done,
      badRoots: badRoots,
      mark: mark,
      retried: bad.isNotEmpty,
    );
    _noticeUnknown(unknown);
    return next;
  }

  /// [gone]·[done] 과 [badRoots] 의 트리를 항목에서 빼고 서버 값으로 되돌린다. 남는 것이 없으면 null.
  Future<QueueEntry?> _excludeFromTrash(
    QueueEntry entry, {
    required Map<String, JsonRow?> server,
    required Set<String> gone,
    required Set<String> done,
    required Set<Object?> badRoots,
    required String? mark,
    bool retried = false,
  }) async {
    final roots = (entry.payload[_rootsKey] as Map?) ?? const {};
    final drop = {
      ...gone,
      ...done,
      for (final id in (entry.payload['task_ids']! as List).cast<String>())
        if (badRoots.contains(roots[id] ?? id)) id,
    };
    var next = _withoutTrashIds(entry, drop);
    if (next != null && retried) {
      next = _withPayload(next, {...next.payload, _trashRetriedKey: true});
    }
    // 안내는 한 번이다: 충돌을 알리면 못 본 글 안내는 하지 않는다.
    if (next != null && badRoots.isNotEmpty) {
      next = _withPayload(next, {...next.payload}..remove(_unseenKey));
    }
    final stored = await _storeServerRows(
      seq: entry.seq,
      mark: mark,
      rereadIfOlder: true,
      read: (attempt) async => [
        for (final id in drop)
          if (!gone.contains(id))
            (
              table: 'tasks',
              id: id,
              row: attempt == 0
                  ? server[id]
                  : await _remote.fetchRow('tasks', id),
            ),
      ],
      also: (_, _) async {
        await _writeTrashEntry(next, entry.seq);
        await _removeLocalTasks(gone);
      },
    );
    if (!stored) {
      throw const RemoteException.network('stale server row');
    }
    if (badRoots.isNotEmpty) {
      // 서버 행을 넣은 뒤라야 부모가 살아 있는 것이 보인다.
      await _store.transaction(() => _reattach(entry.payload));
      _notice(
        SyncNoticeKind.changedElsewhere,
        table: 'tasks',
        rowId: badRoots.first as String,
      );
    } else if (_noticeUnseen(entry.payload, done)) {
      if (next != null) {
        next = _withPayload(next, {...next.payload}..remove(_unseenKey));
        await _writeTrashEntry(next, entry.seq);
      }
    }
    return next;
  }

  QueueEntry _withPayload(QueueEntry entry, Map<String, Object?> payload) =>
      QueueEntry(
        seq: entry.seq,
        kind: entry.kind,
        rowIds: (payload['task_ids']! as List).cast<String>(),
        payload: payload,
        attempts: entry.attempts,
        status: entry.status,
        errorCode: entry.errorCode,
      );

  /// 휴지통 보내기에서 [drop] 을 뺀다: ID·기대 version·효과·대상·뿌리를 함께 고친다. 남는 것이 없으면 null.
  QueueEntry? _withoutTrashIds(QueueEntry entry, Set<String> drop) {
    final payload = entry.payload;
    final rest = [
      for (final id in (payload['task_ids']! as List).cast<String>())
        if (!drop.contains(id)) id,
    ];
    if (rest.isEmpty) {
      return null;
    }
    Map<String, Object?> only(Object? map) => {
      for (final MapEntry(:key, :value) in ((map as Map?) ?? const {}).entries)
        if (!drop.contains(key)) key as String: value,
    };
    final effect = (payload['effect'] as Map?) ?? const {};
    List<Object?> refs(Object? list) => [
      for (final ref in (list as List?) ?? const [])
        if (ref is! Map || !drop.contains(ref['id'])) ref,
    ];
    List<Object?> others(List<Object?> list) => [
      for (final id in list)
        if (!drop.contains(id)) id,
    ];
    return _withPayload(entry, {
      ...payload,
      'task_ids': rest,
      'expected_versions': only(payload['expected_versions']),
      if (payload[_rootsKey] != null) _rootsKey: only(payload[_rootsKey]),
      if (payload[_hiddenKey] case final List<Object?> list)
        _hiddenKey: others(list),
      if (payload[_unseenKey] case final List<Object?> list)
        _unseenKey: others(list),
      'target': {'table': 'tasks', 'id': rest.first},
      'effect': {
        'inserted': refs(effect['inserted']),
        'changed': refs(effect['changed']),
        'deleted': refs(effect['deleted']),
      },
    });
  }

  /// [_withoutTrashIds] 의 결과를 대기열에 쓴다 (트랜잭션 안에서 부른다).
  Future<void> _writeTrashEntry(QueueEntry? next, int seq) => next == null
      ? _store.removeQueueEntry(seq)
      : _store.replaceQueueEntry(
          seq,
          rowIds: next.rowIds,
          payload: next.payload,
        );
}
