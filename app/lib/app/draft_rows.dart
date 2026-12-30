/// 저장 전 글 가운데 앱이 꺼져도 남아야 하는 것을 로컬 DB 에 적는다 (E5·Q235, 사람 결정 2026-12-26: 친 글을 보관하고 다음에
/// 열 때 칸에 되살린다. 강제 종료나 저장할 틈이 없는 종료는 뺀다).
///
/// 치던 글 기록(`typed_journal`)이 없는 곳(안드로이드)에서만 쓴다. 웹은 탭끼리 DB 를 같이 쓰고, 「항목 추가」 글은 기록 장치가
/// 되살린다.
///
/// 줄의 열쇠: `add:<할 일>`(「항목 추가」 칸), `add:<할 일>:send:<항목 ID>`(더하는 중), `quick:<칸>`(빠른 추가 칸),
/// `quick:<칸>:send:<번호>`(만드는 중). 빠른 추가의 줄은 고른 일정(`schedule`)과, 만드는 중이면 만들 할 일 ID(`task`)도
/// 갖는다. 다음 묶음이 열 때 [load] 가 「만드는 중」과 「칸」을 합쳐 칸 글 하나로 되돌린다.
library;

import '../core/rules/quick_add/draft.dart';
import '../core/rules/schedule/schedule_draft.dart';
import '../data/local/local_store.dart';
import '../data/remote/remote.dart' show JsonRow;
import 'unsaved_texts.dart';

/// 「항목 추가」 글이 칸에 남은 까닭이 무료 한도다.
const String draftReasonLimit = 'limit';

class DraftRows {
  DraftRows(this._store, {required this.enabled, required this.track});

  final LocalStore _store;

  /// 이 곳에서 적는가.
  final bool enabled;

  /// 세션이 DB 를 닫기 전에 끝내야 하는 쓰기를 알린다.
  final void Function(Future<void> work) track;

  /// 스스로 로그아웃했다: 지웠고, 늦게 온 실패가 다시 적지 않는다.
  bool _erased = false;

  /// [load] 가 읽는 동안의 쓰기 (줄 → 마지막 값, null 이면 지움). 읽기 전에 쓰면 지난 실행의 줄을 지우거나 덮는다.
  Map<String, JsonRow?>? _held;

  void _write(Future<void> Function() write) {
    if (enabled && !_erased) {
      track(Future<void>.sync(write));
    }
  }

  /// [put] 을 적고 [remove] 를 지운다. 한 번에 된다. 읽는 중이면 모아 두었다가 [load] 가 읽은 것과 합쳐 적는다.
  void _apply({
    Map<String, JsonRow> put = const {},
    Iterable<String> remove = const [],
  }) {
    final held = _held;
    if (held == null) {
      _write(() => _store.applyDrafts(put: put, remove: remove));
      return;
    }
    for (final key in remove) {
      held[key] = null;
    }
    held.addAll(put);
  }

  static String _addKey(String taskId) => 'add:$taskId';
  static String _sendKey(String taskId, String addId) =>
      'add:$taskId:send:$addId';

  /// 「항목 추가」 글 [text] 를 [addId] 로 더하기 시작한다. 칸의 글은 이제 이 줄에 있다.
  void sendingItem(String taskId, String addId, String text) => _apply(
    put: {
      _sendKey(taskId, addId): {'text': text, 'add': addId},
    },
    remove: [_addKey(taskId)],
  );

  /// [addId] 의 일이 끝났다: 더했거나 보관했다.
  void sentItem(String taskId, String addId) =>
      _apply(remove: [_sendKey(taskId, addId)]);

  /// 더하지 못한 [addId] 의 글을 「항목 추가」 칸에 돌려놓았다: 지금 칸의 글 [field] 를 적으면서 「더하는 중」 줄을 지운다.
  void itemReturned(
    String taskId,
    String? addId,
    String field, {
    String? reason,
  }) => _field(
    taskId,
    field,
    reason: reason,
    remove: [?(addId == null ? null : _sendKey(taskId, addId))],
  );

  /// 「항목 추가」 칸에 남은 글. 비었으면 줄을 지운다.
  void itemField(String taskId, String text, {String? reason}) =>
      _field(taskId, text, reason: reason);

  void _field(
    String taskId,
    String text, {
    String? reason,
    List<String> remove = const [],
  }) {
    final blank = text.trim().isEmpty;
    _apply(
      put: {
        if (!blank) _addKey(taskId): {'text': text, 'reason': ?reason},
      },
      remove: [if (blank) _addKey(taskId), ...remove],
    );
  }

  /// 빠른 추가의 줄들 ([QuickAddDrafts.save]). 값이 null 인 줄은 지운다.
  void quick(Map<String, Map<String, String>?> rows) => _apply(
    put: {
      for (final MapEntry(:key, :value) in rows.entries) 'quick:$key': ?value,
    },
    remove: [
      for (final MapEntry(:key, :value) in rows.entries)
        if (value == null) 'quick:$key',
    ],
  );

  /// 스스로 로그아웃했다.
  void erase() {
    if (!enabled) {
      return;
    }
    _erased = true;
    track(() async {
      await _store.applyDrafts(remove: (await _store.drafts()).keys);
    }());
  }

  /// 로그아웃이 실패해 로그인한 채 남았다.
  void resume() => _erased = false;

  /// 적어 둔 글을 [into] 에 되살린다. [discard] 면 되살리지 않고 지운다 (그 사이 다른 계정이 들어왔다). 돌려주는 값은 한도
  /// 때문에 남았던 글이 있는 할 일들이다.
  ///
  /// 화면은 이 읽기를 기다리지 않고 뜬다. 그래서 읽는 동안의 쓰기는 모아 두고([_held]), 다 읽은 뒤에는 기다림 없이 한 번에
  /// 합쳐 적고 넘긴다. 부를 때 [into] 에 이미 있던 글은 같은 실행에서 넘겨받은 것이라 그것이 먼저다(적어 둔 줄과 같은 글이라
  /// 합치면 두 번이 된다). 읽는 동안 친 글은 적어 둔 글 뒤에 둔다.
  Future<Set<String>> load(UnsavedTexts into, {bool discard = false}) async {
    final full = <String>{};
    if (!enabled) {
      return full;
    }
    final had = {
      for (final key in QuickAddDraftKey.values)
        if (into.quickAdd.has(key)) 'quick:${key.name}',
      for (final taskId in into.checklistAdd.keys) _addKey(taskId),
    };
    final held = _held = <String, JsonRow?>{};
    var rows = <String, JsonRow>{};
    // 「더하는 중」·「만드는 중」 가운데 이미 항목·할 일이 된 것.
    final added = <String>{};
    try {
      rows = await _store.drafts();
      for (final MapEntry(:key, :value) in rows.entries) {
        final addId = value['add'];
        if (addId is String &&
            await _store.getRow('checklist_items', addId) != null) {
          added.add(key);
        }
        final taskId = value['task'];
        // 휴지통에 있어도 만든 것이다. 행이 없으면 만들지 못한 것이라 되살린다.
        if (taskId is String && await _store.getRow('tasks', taskId) != null) {
          added.add(key);
        }
      }
    } on Object {
      // 읽지 못한 칸의 줄은 지우지 않는다. 적어 둔 줄은 남아 있다: 다음에 다시 읽는다.
      _held = null;
      _apply(
        put: {for (final MapEntry(:key, :value) in held.entries) key: ?value},
      );
      rethrow;
    }
    _held = null;
    if (_erased) {
      return full;
    }
    if (discard) {
      _apply(
        put: {for (final MapEntry(:key, :value) in held.entries) key: ?value},
        remove: [
          ...rows.keys,
          for (final MapEntry(:key, :value) in held.entries)
            if (value == null) key,
        ],
      );
      return full;
    }
    // 칸(`add:<id>`·`quick:<칸>`)마다 「보내는 중」의 글을 보낸 순서로, 그 뒤에 칸의 글을 모은다.
    final sends = <String, List<String>>{};
    final fields = <String, JsonRow>{};
    for (final MapEntry(:key, :value) in rows.entries) {
      if (!key.startsWith('add:') && !key.startsWith('quick:')) {
        continue; // 다른 쓰임의 줄 (대기 중인 삭제)
      }
      final parts = key.split(':');
      final field = '${parts[0]}:${parts[1]}';
      if (parts.length > 2) {
        (sends[field] ??= []).add(key);
      } else {
        fields[field] = value;
      }
    }
    final composed = <String, JsonRow>{};
    for (final field in {...fields.keys, ...sends.keys}) {
      final left = fields[field];
      JsonRow? base = left;
      // 일정은 글과 함께 간다 ([QuickAddDrafts.giveBack] 의 규칙): 칸에 친 글의 것이 먼저, 없으면 먼저 보낸 것의 것.
      var schedule = left?['schedule'];
      final texts = <String>[];
      for (final send in sends[field] ?? const <String>[]) {
        if (!added.contains(send)) {
          texts.add('${rows[send]!['text']}');
          base ??= rows[send];
          schedule ??= rows[send]!['schedule'];
        }
      }
      final leftText = '${left?['text'] ?? ''}';
      if (leftText.isNotEmpty) {
        texts.add(leftText);
      }
      final text = texts.join(' ');
      if (text.trim().isNotEmpty) {
        composed[field] = {...?base, 'text': text, 'schedule': ?schedule}
          ..remove('add')
          ..remove('task');
      }
    }
    // 다음에 또 읽을 때를 위해 칸의 줄 하나로 모은다. 읽는 동안의 쓰기와 함께 한 번에 옮긴다.
    final put = {...composed};
    final remove = {
      for (final key in rows.keys)
        if (key.startsWith('add:') || key.startsWith('quick:')) key,
    };
    for (final MapEntry(:key, :value) in held.entries) {
      final old = composed[key];
      if (old == null || had.contains(key)) {
        if (value == null) {
          put.remove(key);
          remove.add(key);
        } else {
          put[key] = value;
        }
      } else if (value != null) {
        // 지난 글을 보지 못한 채 친 것: 지난 글 뒤에 둔다. 지운 것(value == null)은 지난 글에 닿지 않는다.
        put[key] = {
          ...value,
          ...old,
          'text': '${old['text']} ${value['text']}',
          // 방금 친 글에 고른 일정이 먼저다.
          'schedule': ?(value['schedule'] ?? old['schedule']),
        };
      }
    }
    _apply(put: put, remove: remove);
    for (final MapEntry(key: field, :value) in composed.entries) {
      if (had.contains(field)) {
        continue;
      }
      final text = '${value['text']}';
      final [kind, name] = field.split(':');
      if (kind == 'add') {
        final typed = into.checklistAdd[name];
        into.checklistAdd[name] = typed == null ? text : '$text $typed';
        if (value['reason'] == draftReasonLimit) {
          full.add(name);
        }
      } else {
        final key = QuickAddDraftKey.values.asNameMap()[name];
        if (key != null) {
          final parentId = value['parent'] as String?;
          // 열린 창이면 칸의 글 앞에, 아니면 보관함의 글 앞에 합친다.
          into.quickAdd.giveOlder(
            key,
            text,
            origin: parentId == null
                ? null
                : (parentId: parentId, title: '${value['title'] ?? ''}'),
            schedule: ScheduleDraft.tryParse(value['schedule'] as String?),
          );
        }
      }
    }
    return full;
  }
}
