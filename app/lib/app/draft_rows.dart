/// 저장 전 글 가운데 앱이 꺼져도 남아야 하는 것을 로컬 DB 에 적는다 (E5·Q235, 사람 결정 2026-12-26: 친 글을 보관하고 다음에
/// 열 때 칸에 되살린다. 강제 종료나 저장할 틈이 없는 종료는 뺀다).
///
/// 치던 글 기록(`typed_journal`)이 없는 곳(안드로이드)에서만 쓴다. 웹은 탭끼리 DB 를 같이 쓰고, 「항목 추가」 글은 기록 장치가
/// 되살린다.
///
/// 줄의 열쇠: `add:<할 일>`(「항목 추가」 칸), `add:<할 일>:send:<항목 ID>`(더하는 중), `quick:<칸>`(빠른 추가 칸),
/// `quick:<칸>:send:<번호>`(만드는 중). 다음 묶음이 열 때 [load] 가 「만드는 중」과 「칸」을 합쳐 칸 글 하나로 되돌린다.
library;

import '../core/rules/quick_add/draft.dart';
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

  void _write(Future<void> Function() write) {
    if (enabled && !_erased) {
      track(Future<void>.sync(write));
    }
  }

  /// [put] 을 적고 [remove] 를 지운다. 한 번에 된다.
  void _apply({
    Map<String, JsonRow> put = const {},
    List<String> remove = const [],
  }) => _write(() => _store.applyDrafts(put: put, remove: remove));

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

  /// 적어 둔 글을 [into] 에 되살린다. 같은 실행에서 넘겨받은 글이 있으면 그것이 먼저다. 돌려주는 값은 한도 때문에 남았던
  /// 글이 있는 할 일들이다. [discard] 면 되살리지 않고 지운다 (그 사이 다른 계정이 들어왔다).
  Future<Set<String>> load(UnsavedTexts into, {bool discard = false}) async {
    final full = <String>{};
    if (!enabled) {
      return full;
    }
    final rows = await _store.drafts();
    if (discard) {
      await _store.applyDrafts(remove: rows.keys);
      return full;
    }
    // 칸(`add:<id>`·`quick:<칸>`)마다 「보내는 중」의 글을 보낸 순서로 모은다.
    final sends = <String, List<MapEntry<String, JsonRow>>>{};
    final fields = <String, JsonRow>{};
    for (final entry in rows.entries) {
      final parts = entry.key.split(':');
      final field = '${parts[0]}:${parts[1]}';
      if (parts.length > 2) {
        (sends[field] ??= []).add(entry);
      } else {
        fields[field] = entry.value;
      }
    }
    for (final field in {...fields.keys, ...sends.keys}) {
      final left = fields[field];
      final leftText = '${left?['text'] ?? ''}';
      final texts = <String>[];
      JsonRow? origin = left;
      for (final send in sends[field] ?? const <MapEntry<String, JsonRow>>[]) {
        final addId = send.value['add'] as String?;
        final text = '${send.value['text']}';
        final added =
            addId != null &&
            await _store.getRow('checklist_items', addId) != null;
        if (!added) {
          texts.add(text);
          origin ??= send.value;
        }
      }
      if (leftText.isNotEmpty) {
        texts.add(leftText);
      }
      final text = texts.join(' ');
      // 다음에 또 읽을 때를 위해 칸의 줄 하나로 모은다. 한 번에 옮긴다.
      final blank = text.trim().isEmpty;
      await _store.applyDrafts(
        put: {
          if (!blank) field: {...?origin, 'text': text}..remove('add'),
        },
        remove: [
          if (blank) field,
          for (final send
              in sends[field] ?? const <MapEntry<String, JsonRow>>[])
            send.key,
        ],
      );
      if (blank) {
        continue;
      }
      final [kind, name] = field.split(':');
      if (kind == 'add') {
        into.checklistAdd.putIfAbsent(name, () => text);
        if (left?['reason'] == draftReasonLimit) {
          full.add(name);
        }
      } else {
        final key = QuickAddDraftKey.values.asNameMap()[name];
        if (key != null && !into.quickAdd.has(key)) {
          final parentId = origin?['parent'] as String?;
          into.quickAdd.keep(
            key,
            text,
            origin: parentId == null
                ? null
                : (parentId: parentId, title: '${origin?['title'] ?? ''}'),
          );
        }
      }
    }
    return full;
  }
}
