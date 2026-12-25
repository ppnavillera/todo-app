/// 아직 저장되지 않은 치던 글의 임시 기록 (Q176, 사람 결정 2026-12-25). 새로 고침·탭 닫기·창 닫기에서는 페이지가 비동기
/// 저장을 마치지 못하므로, 치는 대로 브라우저 저장소에 **바로(동기)** 적고 저장이 끝나면 지운다. 남은 것은 다음 실행이 기존
/// 저장 경로로 저장한다 (`typed_replay.dart`). 순수 Dart — 저장소는 [JournalStorage] 로 받는다.
///
/// - 열쇠: `todo.typed.v1|사용자|페이지|할 일|칸`. 칸은 `title`·`content`·`item:<항목 ID>`·`add:<새 항목 ID>`.
/// - 사용자마다 따로이고, 로그아웃·계정 전환 때 지운다 ([close]·[eraseOtherUsers]).
/// - 살아 있는 다른 탭의 기록은 건드리지 않는다 ([JournalStorage.whenGone]).
library;

import 'dart:convert';

import '../../core/clock/clock.dart';
import 'id_generator.dart';

/// 페이지가 죽어도 남는 문자열 저장소 (웹의 `localStorage`). 어느 것도 던지지 않아도 되지만 던져도 된다.
abstract interface class JournalStorage {
  /// 이 페이지의 ID (새로 열 때마다 다르다).
  String get pageId;

  List<String> keys();
  String? read(String key);
  void write(String key, String value);
  void remove(String key);

  /// [pageId] 의 페이지가 살아 있지 않을 때만, 다른 페이지가 같이 하지 못하게 그 페이지의 잠금을 쥐고 [action] 을 한다.
  Future<void> whenGone(String pageId, Future<void> Function() action);
}

const String titleSlot = 'title';
const String contentSlot = 'content';
const String _itemPrefix = 'item:';
const String _addPrefix = 'add:';
const String _prefix = 'todo.typed.v1';

String itemSlot(String itemId) => '$_itemPrefix$itemId';

/// 기록 한 줄.
class TypedEntry {
  const TypedEntry({
    required this.key,
    required this.taskId,
    required this.slot,
    required this.text,
    required this.bases,
    required this.at,
  });

  final String key;
  final String taskId;
  final String slot;

  /// 마지막으로 친 글.
  final String text;

  /// 이 글이 덮어도 되는 값: 치기 시작한 때의 값과 그 뒤 이 페이지가 저장하려던 값(맨 끝이 마지막). 행의 값이 이 중 하나가
  /// 아니면 다른 곳에서 바뀐 것이다. 「항목 추가」는 비어 있다.
  final List<String> bases;

  /// 처음 적은 때 (여러 줄을 친 순서대로 넣는다).
  final int at;

  String? get itemId =>
      slot.startsWith(_itemPrefix) ? slot.substring(_itemPrefix.length) : null;

  /// 「항목 추가」 줄의 글이면 그 항목이 받을 ID. 같은 ID 로만 더하므로 두 번 생기지 않는다.
  String? get addId =>
      slot.startsWith(_addPrefix) ? slot.substring(_addPrefix.length) : null;
}

class TypedJournal {
  TypedJournal({
    required JournalStorage storage,
    required this.userId,
    required bool Function() enabled,
    Clock clock = const SystemClock(),
    IdGenerator? newId,
  }) : _storage = storage,
       _enabled = enabled,
       _clock = clock,
       _newId = newId ?? secureUuidGenerator();

  final JournalStorage _storage;
  final String userId;

  /// 로컬 DB 가 영속일 때만 적는다 (메모리 DB 모드는 지금과 같게 둔다).
  final bool Function() _enabled;
  final Clock _clock;
  final IdGenerator _newId;

  /// 이 페이지가 적은 줄 (저장소와 같다). 읽을 때 저장소를 다시 해석하지 않는다.
  final Map<String, TypedEntry> _own = {};

  /// 할 일 → 지금 「항목 추가」 줄의 글이 쓰는 항목 ID.
  final Map<String, String> _adding = {};

  /// 할 일 → 다시 읽어 옮겨 두었고 아직 칸에 들어가지 않은 글의 항목 ID.
  final Map<String, String> _parked = {};
  bool _closed = false;

  bool get _writable => !_closed && _enabled();

  TaskJournal forTask(String taskId) => TaskJournal._(this, taskId);

  // ── 적기 ────────────────────────────────────────────────────────

  String _key(String taskId, String slot) =>
      '$_prefix|$userId|${_storage.pageId}|$taskId|$slot';

  bool _has(String taskId, String slot) => _own.containsKey(_key(taskId, slot));

  void _type(String taskId, String slot, String text, String base) {
    if (!_writable) {
      return;
    }
    final old = _own[_key(taskId, slot)];
    // 비운 항목 제목은 적지 않는다: 새로 고침이 항목을 지우지 않는다 (뒤로 갈 때와 같다, 사람 결정 2026-12-24).
    if (slot.startsWith(_itemPrefix) && text.trim().isEmpty) {
      _drop(taskId, slot);
      return;
    }
    final bases = old == null
        ? [base]
        : old.bases.contains(base)
        ? old.bases
        : [base, ...old.bases];
    if (bases.length == 1 && bases.single == text) {
      _drop(taskId, slot); // 고치기 전 값으로 되돌렸다
      return;
    }
    _put(taskId, slot, text, bases, old?.at);
  }

  void _submitted(String taskId, String slot, String value) {
    final old = _own[_key(taskId, slot)];
    if (!_writable || old == null || old.bases.lastOrNull == value) {
      return;
    }
    _put(taskId, slot, old.text, [...old.bases, value], old.at);
  }

  /// [value] 를 저장했다. 친 글이 그 값이고 뒤에 저장하려던 다른 값이 없으면 지운다. 아니면 앞의 값들은 더 필요 없다.
  void _saved(String taskId, String slot, String value) {
    final old = _own[_key(taskId, slot)];
    if (!_writable || old == null) {
      return;
    }
    final typed = slot.startsWith(_itemPrefix) ? old.text.trim() : old.text;
    final at = old.bases.indexOf(value);
    if (typed == value && (at < 0 || at == old.bases.length - 1)) {
      _drop(taskId, slot);
      return;
    }
    _put(
      taskId,
      slot,
      old.text,
      at < 0 ? [value] : old.bases.sublist(at),
      old.at,
    );
  }

  void _drop(String taskId, String slot) {
    final key = _key(taskId, slot);
    if (_own.remove(key) != null) {
      _guard(() => _storage.remove(key));
    }
  }

  void _put(
    String taskId,
    String slot,
    String text,
    List<String> bases,
    int? at,
  ) {
    final key = _key(taskId, slot);
    final entry = TypedEntry(
      key: key,
      taskId: taskId,
      slot: slot,
      text: text,
      bases: bases,
      at: at ?? _clock.now().microsecondsSinceEpoch,
    );
    _own[key] = entry;
    try {
      _storage.write(
        key,
        jsonEncode({'text': text, 'bases': bases, 'at': entry.at}),
      );
    } on Object {
      // 저장소가 가득 찼거나 막혔다: 옛 글이 남아 되살아나지 않게 지운다.
      _guard(() => _storage.remove(key));
    }
  }

  // ── 「항목 추가」 줄 ──────────────────────────────────────────────

  void _typeAdd(String taskId, String text) {
    if (!_writable) {
      return;
    }
    final current = _adding[taskId];
    if (text.trim().isEmpty) {
      if (current != null) {
        _adding.remove(taskId);
        _drop(taskId, '$_addPrefix$current');
      }
      return;
    }
    final id = current ?? (_adding[taskId] = _newId());
    final old = _own[_key(taskId, '$_addPrefix$id')];
    _put(taskId, '$_addPrefix$id', text, const [], old?.at);
  }

  /// 지금 글을 더하려고 꺼낸다: 그 글의 항목 ID. 줄은 더해질 때까지 남고, 이 뒤에 치는 글은 새 ID 를 받는다.
  String? _takeAdd(String taskId) => _adding.remove(taskId);

  void _added(String taskId, String? id) {
    if (id != null) {
      _drop(taskId, '$_addPrefix$id');
    }
  }

  /// 더하지 못했다(한도·오류): 글이 칸에 남으므로 그 ID 를 다시 지금 것으로 한다.
  void _addFailed(String taskId, String? id) {
    if (id != null && _has(taskId, '$_addPrefix$id')) {
      _adding.putIfAbsent(taskId, () => id);
    }
  }

  // ── 지우기·다시 읽기 ──────────────────────────────────────────────

  /// 다른 계정의 기록을 지운다 (계정 전환).
  void eraseOtherUsers() {
    for (final key in _allKeys()) {
      if (_parts(key)?[1] != userId) {
        _guard(() => _storage.remove(key));
      }
    }
  }

  /// 로그아웃·계정 전환: 이 계정의 기록을 모두 지우고 더 적지 않는다.
  void close() {
    _closed = true;
    _own.clear();
    _adding.clear();
    _parked.clear();
    for (final key in _allKeys()) {
      if (_parts(key)?[1] == userId) {
        _guard(() => _storage.remove(key));
      }
    }
  }

  /// 살아 있지 않은 페이지가 남긴 이 계정의 줄을 페이지마다 친 순서대로 [apply] 에 넘긴다. [apply] 가 `done` 을 부른 줄은
  /// 지운다. [apply] 가 던지면 남은 줄은 다음 실행에서 다시 한다.
  Future<void> replayGone(
    Future<void> Function(
      List<TypedEntry> entries,
      void Function(TypedEntry entry) done,
    )
    apply,
  ) async {
    final pages = <String>{
      for (final key in _allKeys())
        if (_parts(key) case final p? when p[1] == userId) p[2],
    }..remove(_storage.pageId);
    for (final page in pages) {
      await _storage.whenGone(page, () async {
        // 잠금을 얻은 뒤에 다시 읽는다: 그 사이 다른 탭이 처리했을 수 있다.
        final entries = <TypedEntry>[];
        for (final key in _allKeys()) {
          final parts = _parts(key);
          if (parts == null || parts[1] != userId || parts[2] != page) {
            continue;
          }
          final entry = _decode(key, parts);
          if (entry == null) {
            _guard(() => _storage.remove(key));
          } else {
            entries.add(entry);
          }
        }
        entries.sort((a, b) => a.at.compareTo(b.at));
        if (_closed || entries.isEmpty) {
          return;
        }
        try {
          await apply(entries, (entry) {
            _guard(() => _storage.remove(entry.key));
          });
        } on Object {
          // 저장하지 못했다: 남겨 둔다.
        }
      });
    }
  }

  /// 다시 읽은 「항목 추가」 글을 이 페이지의 것으로 옮긴다 (한도에 걸려 칸에 남길 때). 그 할 일에 옮겨 둔 글이 이미 있으면
  /// 줄만 옮기고 false. ID 는 상세가 그 글을 칸에 넣을 때 잇는다 ([_resumeAdd]): 먼저 이으면 이미 열린 빈 칸에 친 글이 덮는다.
  bool adoptAdd(TypedEntry entry) {
    final id = entry.addId;
    if (id == null || !_writable) {
      return false;
    }
    _put(entry.taskId, entry.slot, entry.text, const [], entry.at);
    return _parked.putIfAbsent(entry.taskId, () => id) == id;
  }

  void _resumeAdd(String taskId) {
    final id = _parked.remove(taskId);
    if (id != null) {
      _adding.putIfAbsent(taskId, () => id);
    }
  }

  List<String> _allKeys() {
    try {
      return [
        for (final key in _storage.keys())
          if (key.startsWith('$_prefix|')) key,
      ];
    } on Object {
      return const [];
    }
  }

  static List<String>? _parts(String key) {
    final parts = key.split('|');
    return parts.length == 5 ? parts : null;
  }

  TypedEntry? _decode(String key, List<String> parts) {
    try {
      final json = jsonDecode(_storage.read(key)!) as Map<String, Object?>;
      return TypedEntry(
        key: key,
        taskId: parts[3],
        slot: parts[4],
        text: json['text']! as String,
        bases: (json['bases']! as List).cast<String>(),
        at: json['at']! as int,
      );
    } on Object {
      return null;
    }
  }

  static void _guard(void Function() action) {
    try {
      action();
    } on Object {
      // 저장소가 막혔다: 기록은 덤이라 화면의 저장을 막지 않는다.
    }
  }
}

/// 할 일 하나의 [TypedJournal].
class TaskJournal {
  TaskJournal._(this._journal, this.taskId);

  final TypedJournal _journal;
  final String taskId;

  bool has(String slot) => _journal._has(taskId, slot);

  /// [slot] 의 글을 적는다. [base] 는 치기 시작한 때의 값.
  void type(String slot, String text, {required String base}) =>
      _journal._type(taskId, slot, text, base);

  /// [value] 를 저장하기 시작한다.
  void submitted(String slot, String value) =>
      _journal._submitted(taskId, slot, value);

  /// [value] 의 저장이 끝났다.
  void saved(String slot, String value) => _journal._saved(taskId, slot, value);

  void drop(String slot) => _journal._drop(taskId, slot);

  void typeAdd(String text) => _journal._typeAdd(taskId, text);
  String? takeAdd() => _journal._takeAdd(taskId);
  void added(String? id) => _journal._added(taskId, id);
  void addFailed(String? id) => _journal._addFailed(taskId, id);

  /// 옮겨 둔 글을 칸에 넣었다: 이 뒤에 친 글은 그 글의 ID 를 잇는다.
  void resumeAdd() => _journal._resumeAdd(taskId);
}
