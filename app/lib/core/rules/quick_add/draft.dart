/// 빠른 추가 입력 보관 — spec.md §5.7 「아무것도 만들지 않고 닫으면 … 보관하고 저장하면 비운다」 [추정], F2 4 [확인], Q119 (4), 사람 결정 H-i, 4B-2 계약 단계 1·A20.
///
/// 한 개(하위 할 일 전용 키는 따로 한 개) 보관한다 (`quickAddDraftScope` = `app-session`).
/// 글은 [QuickAddDrafts.save] 가 있으면(안드로이드) 앱이 꺼진 뒤에도 고른 일정(날짜·시각·마감·반복·알림)과 함께 남는다
/// (Q235, D-차). 보낸 것은 만들 할 일의 ID 도 적어, 이미 만들었으면 되살리지 않는다.
/// 세션이 끊겼다가 같은 계정이 다시 들어오면 되살린다. 다른 계정이 들어오거나 스스로 로그아웃하면 버린다 (사람 결정 2026-12-26).
/// 공백만 있는 글은 빈 칸으로 보고 보관하지 않는다 (Q61: 공백 제목은 저장이 막히므로 닫은 뒤 되살아나 뒤 입력에 붙지 않게 한다).
library;

import 'dart:async';

import '../schedule/schedule_draft.dart';
import 'returned_text.dart';

/// 입력을 보관하는 열쇠: 일반 빠른 추가와 하위 할 일 전용 팝업은 섞이지 않는다 (§5.7 「결과는 요청 키로 …」).
enum QuickAddDraftKey { general, subtask }

/// 하위 할 일 창의 글이 어느 부모에게 치던 것인지. 다른 부모에서 열릴 때 그 제목을 알린다 (Q228, 사람 결정 2026-12-26).
typedef QuickAddOrigin = ({String parentId, String title});

/// 열려 있는 창이 저장하지 못한 글을 돌려받는다. 돌려주는 값은 합친 뒤의 칸 글, 그 부모, 고른 일정이다.
typedef QuickAddReceiver =
    ({String text, QuickAddOrigin? origin, ScheduleDraft? schedule}) Function(
      String failed,
      ScheduleDraft? schedule,
      QuickAddOrigin? origin,
    );

class QuickAddDrafts {
  /// 보관 범위는 `quickAddDraftScope`(`policies.dart`, `app-session`) 하나뿐이라 따로 받지 않는다: 이 모듈은 메모리에 두고,
  /// 앱이 꺼진 뒤에도 남길 글은 [save] 로 넘긴다.
  QuickAddDrafts();

  final Map<QuickAddDraftKey, String> _drafts = {};
  final Map<QuickAddDraftKey, ScheduleDraft> _schedules = {};
  final Map<QuickAddDraftKey, QuickAddOrigin> _origins = {};

  /// 저장하지 못해 칸 앞에 돌려놓은 글 (보낸 순서를 지키는 데 쓴다).
  final Map<QuickAddDraftKey, ReturnedText> _returned = {};
  final Map<QuickAddDraftKey, QuickAddReceiver> _receivers = {};

  /// 열린 창이 지금 칸의 글을 적는 함수 ([flushOpen]).
  final Map<QuickAddDraftKey, void Function()> _flushers = {};

  /// 열린 창의 지금 칸 글 ([unsent]).
  final Map<QuickAddDraftKey, String Function()> _fields = {};

  /// 만드는 중인 것의 표 → (칸, 끝남).
  final Map<String, ({QuickAddDraftKey key, Completer<void> ended})>
  _sendingNow = {};

  /// 만드는 중인 것이 모두 끝나면(만들었거나 돌려놓으면) 끝난다.
  Future<void> get settled =>
      Future.wait([for (final s in _sendingNow.values) s.ended.future]);

  /// [key] 칸에 아직 만들지 않은 글이 있는가: 열린 창이면 칸의 글, 아니면 보관한 글. 만드는 중인 것도 센다.
  bool unsent(QuickAddDraftKey key) =>
      (_fields[key]?.call() ?? restore(key)).trim().isNotEmpty ||
      _sendingNow.values.any((s) => s.key == key);

  /// 앱이 꺼져도 남아야 하는 글을 적는 곳. 열쇠는 칸(`general`·`subtask`)이나 만드는 중(`…:send:<번호>`), 값이 null 이면
  /// 지운다. 한 번에 넘긴 것은 한 번에 적는다. 없으면 메모리에만 둔다.
  void Function(Map<String, Map<String, String>?> rows)? save;
  int _tickets = 0;

  /// 만들 할 일의 ID 를 미리 정하는 곳. 없으면 저장하는 쪽이 정한다.
  String Function()? newId;

  /// 아무것도 만들지 않고 닫을 때 부른다: [text] 가 비어 있지 않으면 고른 날짜·반복([schedule])과 함께 보관하고(사람 결정 2026-12-26),
  /// 비면(공백만 포함) 그 키의 보관을 지운다.
  void keep(
    QuickAddDraftKey key,
    String text, {
    ScheduleDraft? schedule,
    QuickAddOrigin? origin,
  }) {
    _remember(key, text, schedule: schedule, origin: origin);
    note(key, text, origin: origin, schedule: schedule);
  }

  /// [keep] 가운데 메모리에 두는 것.
  void _remember(
    QuickAddDraftKey key,
    String text, {
    ScheduleDraft? schedule,
    QuickAddOrigin? origin,
  }) {
    _drafts.remove(key);
    _schedules.remove(key);
    _origins.remove(key);
    if (text.trim().isEmpty) {
      _returned.remove(key);
      return;
    }
    _drafts[key] = text;
    if (schedule != null) {
      _schedules[key] = schedule;
    }
    if (origin != null) {
      _origins[key] = origin;
    }
  }

  /// 다시 열 때 되살릴 글. 없으면 빈 글자.
  String restore(QuickAddDraftKey key) => _drafts[key] ?? '';

  /// 글과 함께 보관한 날짜·반복. 고른 적이 없으면 null.
  ScheduleDraft? restoreSchedule(QuickAddDraftKey key) => _schedules[key];

  /// 보관한 글이 치던 하위 할 일의 부모. 일반 빠른 추가면 null.
  QuickAddOrigin? restoreOrigin(QuickAddDraftKey key) => _origins[key];

  /// 저장하면 비운다.
  void clear(QuickAddDraftKey key) => keep(key, '');

  /// 칸의 글 [sent] 를 떼어 보냈다. [schedule] 은 그 글의 일정, [taskId] 는 만들 할 일의 ID 다. 앞서 돌려놓은 글은 여기에 들어 있으므로 순서 기록을 새로 시작한다. 돌려주는 값은 [done]·
  /// [giveBack] 에 넘길 표다.
  String detached(
    QuickAddDraftKey key,
    String sent, {
    QuickAddOrigin? origin,
    ScheduleDraft? schedule,
    String? taskId,
  }) {
    // 보낸 글은 이제 칸의 것이 아니다: 되살린 글이 보관함에 남으면 저장을 기다리는 사이 다시 연 창에 또 보인다.
    _remember(key, '');
    final ticket = '${key.name}:send:${++_tickets}';
    _sendingNow[ticket] = (key: key, ended: Completer<void>());
    save?.call({
      ticket: {..._row(sent, origin, schedule), 'task': ?taskId},
      key.name: null,
    });
    return ticket;
  }

  /// 보낸 것을 만들었다.
  void done(String ticket) {
    save?.call({ticket: null});
    _sendingNow.remove(ticket)?.ended.complete();
  }

  /// 보관함은 그대로 두고 [key] 칸의 지금 글만 적는다 (창이 열려 있는 동안).
  void note(
    QuickAddDraftKey key,
    String text, {
    QuickAddOrigin? origin,
    ScheduleDraft? schedule,
  }) => save?.call({key.name: _rowOrNull(text, origin, schedule)});

  Map<String, String>? _rowOrNull(
    String text,
    QuickAddOrigin? origin,
    ScheduleDraft? schedule,
  ) => text.trim().isEmpty ? null : _row(text, origin, schedule);

  Map<String, String> _row(
    String text,
    QuickAddOrigin? origin,
    ScheduleDraft? schedule,
  ) => {
    'text': text,
    if (origin != null) 'parent': origin.parentId,
    if (origin != null) 'title': origin.title,
    'schedule': ?schedule?.encode(),
  };

  /// 열린 창의 글을 지금 적는다 (세션이 끝날 때: 창이 닫히는 것은 그 뒤일 수 있다).
  void flushOpen() {
    for (final flush in [..._flushers.values]) {
      flush();
    }
  }

  /// [giveOlder] 가 넣는 중이다.
  bool _older = false;

  /// 보냈으나 저장하지 못한 글 [failed] 를 칸의 글 [current] 와 합친 모양 ([ReturnedText]).
  String returnedText(QuickAddDraftKey key, String failed, String current) {
    final returned = _returned[key] ??= ReturnedText();
    return _older
        ? returned.prepend(failed, current)
        : returned.merge(failed, current);
  }

  /// 지난 실행에서 적어 둔 글을 되살린다. [giveBack] 과 같되, 먼저 실패해 돌아온 것이 있어도 그 앞이다.
  void giveOlder(
    QuickAddDraftKey key,
    String text, {
    QuickAddOrigin? origin,
    ScheduleDraft? schedule,
  }) {
    _older = true;
    try {
      giveBack(key, text, origin: origin, schedule: schedule);
    } finally {
      _older = false;
    }
  }

  /// 저장하지 못한 글을 돌려놓는다. 창이 열려 있으면 그 칸에, 닫혀 있으면 보관함에 넣는다.
  /// 날짜는 글과 함께 간다: 그 뒤에 친 글이 없으면 보낸 것의 날짜, 있으면 그 글에 고른 날짜가 먼저다.
  /// [ticket] 의 줄은 돌려놓은 글을 적는 것과 한 번에 지운다.
  void giveBack(
    QuickAddDraftKey key,
    String failed, {
    ScheduleDraft? schedule,
    QuickAddOrigin? origin,
    String? ticket,
  }) {
    final receiver = _receivers[key];
    final String text;
    final QuickAddOrigin? from;
    final ScheduleDraft? chosen;
    if (receiver != null) {
      (text: text, origin: from, schedule: chosen) = receiver(
        failed,
        schedule,
        origin,
      );
    } else {
      final current = restore(key);
      text = returnedText(key, failed, current);
      from = origin ?? _origins[key];
      _remember(
        key,
        text,
        schedule: current.isEmpty
            ? schedule ?? _schedules[key]
            : _schedules[key] ?? schedule,
        origin: from,
      );
      chosen = _schedules[key];
    }
    save?.call({key.name: _rowOrNull(text, from, chosen), ?ticket: null});
    _sendingNow.remove(ticket)?.ended.complete();
  }

  /// 열린 창이 돌려받겠다고 알린다. 닫을 때 [unlisten].
  void listen(
    QuickAddDraftKey key,
    QuickAddReceiver receiver, {
    void Function()? flush,
    String Function()? field,
  }) {
    _receivers[key] = receiver;
    if (field != null) {
      _fields[key] = field;
    }
    if (flush != null) {
      _flushers[key] = flush;
    }
  }

  void unlisten(QuickAddDraftKey key, QuickAddReceiver receiver) {
    if (_receivers[key] == receiver) {
      _receivers.remove(key);
      _flushers.remove(key);
      _fields.remove(key);
    }
  }

  bool has(QuickAddDraftKey key) => _drafts.containsKey(key);
}
