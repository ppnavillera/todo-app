/// version 충돌 병합 (00 §8.3, sync-contract U1~U3, ITEM-104·105). 순수 Dart — Flutter·Supabase·drift 를 가져오지 않는다.
///
/// 일반 수정이 `VERSION_CONFLICT`(서버 행 포함)를 받으면 항목에 저장해 둔 `base`(내가 고치기 전 값)와 서버 행을 비교한다.
/// 내가 바꾼 필드마다 한 갈래만 탄다 (Q60):
///  (가) 서버 값이 `base` 와 같다(서버는 그 필드를 안 바꿨다) → **내 값을 다시 적용** (둘 다 남는다, U3).
///  (나) 서버 값이 바뀌었고 내 값과 다르다 → **서버 값을 두고** 「다른 기기에서 바뀜」 안내, 그 필드는 다시 보내지 않는다 (U1).
///       단 자동 저장 중인 제목·본문은 예외로 **내 값을 다시 적용**한다 (U2). 덮이는 서버의 글은 보관하고 알린다
///       (사람 결정 2026-12-25, [judgeTextChain] 의 `overwritten`).
///  (다) 서버 값이 바뀌었는데 내 값과 같다 → 할 일 없음, 안내 없음 (Q60 임시).
library;

/// 자동 저장 중인 제목·본문 (00 §8.3 「자동 저장 중인 제목·본문은 예외」).
const Set<String> autosaveProtectedFields = {'title', 'content'};

/// 충돌 병합 결과.
class ConflictResolution {
  const ConflictResolution({required this.resend, required this.serverWins});

  /// 서버 행 version 을 기대 version 으로 다시 보낼 필드와 내 값. 비어 있으면 보낼 것이 없다.
  final Map<String, Object?> resend;

  /// 서버 값을 두기로 한 필드 (안내를 띄운다).
  final Set<String> serverWins;

  /// 「다른 기기에서 바뀜」 안내를 낼지 (서버 값을 둔 필드가 하나라도 있으면 true).
  bool get notice => serverWins.isNotEmpty;

  /// 로컬 행: 서버 행 위에 내가 다시 적용할 값을 얹는다.
  Map<String, Object?> localRow(Map<String, Object?> server) => {
    ...server,
    ...resend,
  };
}

/// [mine] = 내가 바꾼 필드와 내 값, [base] = 그 필드의 고치기 전 값, [server] = 충돌 때 받은 서버 행.
ConflictResolution resolveFieldConflict({
  required Map<String, Object?> base,
  required Map<String, Object?> mine,
  required Map<String, Object?> server,
  bool autosave = false,
  Set<String> autosaveFields = autosaveProtectedFields,
}) {
  final resend = <String, Object?>{};
  final serverWins = <String>{};
  for (final entry in mine.entries) {
    final field = entry.key;
    final mineValue = entry.value;
    final serverValue = server[field];
    if (deepEquals(serverValue, base[field])) {
      resend[field] = mineValue; // (가) 서버는 안 바꿨다 → 내 값을 다시 적용
    } else if (deepEquals(serverValue, mineValue)) {
      continue; // (다) 서버가 바뀌었는데 내 값과 같다 → 할 일 없음, 안내 없음
    } else if (autosave && autosaveFields.contains(field)) {
      resend[field] = mineValue; // 자동 저장 중인 제목·본문 → 내 값을 다시 적용, 안내 없음
    } else {
      serverWins.add(field); // (나) 서버 값을 두고 안내
    }
  }
  return ConflictResolution(resend: resend, serverWins: serverWins);
}

/// 대기열에 이어 선 같은 행의 수정 하나. [typingNow] 는 켜져 있는 실행이 친 자동 저장인가 (00 §8.3 예외).
typedef QueuedEdit = ({
  Map<String, Object?> base,
  Map<String, Object?> changes,
  bool typingNow,
});

/// 글이 아니면서 쌓인 수정 전체로 판정하는 할 일 필드 (6B D18, 결B14, Q211). 값이 그대로 견줘지고 「치는 글」 예외가 없다.
const Set<String> chainValueFields = {'priority', 'tags', 'list_id'};

/// 필드 [fields] 를 같은 행의 쌓인 수정 [chain](보내는 순서) 전체로 판정한다 (00 §8.3, Q178·Q179).
///
/// - `kept`: 지지 않는 필드. 서버 값이 내 것 가운데 하나(첫 수정 전의 값이거나 내가 쓴 값, 응답만 잃은 수정도 여기다)라 남의
///   변경이 아니거나, 마지막 수정이 지금 치는 글이다.
/// - `lost`: 서버 값을 두는 필드 → 내가 마지막에 쓴 값.
/// - `overwritten`: 지금 치는 글이 이겨서 덮이는 남의 값 → 서버 값.
({
  Set<String> kept,
  Map<String, Object?> lost,
  Map<String, Object?> overwritten,
})
judgeTextChain({
  required List<QueuedEdit> chain,
  required Map<String, Object?> server,
  required Set<String> fields,
}) {
  final kept = <String>{};
  final lost = <String, Object?>{};
  final overwritten = <String, Object?>{};
  for (final field in fields) {
    final edits = [
      for (final edit in chain)
        if (edit.changes.containsKey(field)) edit,
    ];
    if (edits.isEmpty || !server.containsKey(field)) {
      continue;
    }
    final mine = [
      edits.first.base[field],
      for (final edit in edits) edit.changes[field],
    ];
    final isValue = chainValueFields.contains(field);
    final ownValue = mine.any(
      (value) => isValue
          ? deepEquals(value, server[field])
          : sameText(value, server[field]),
    );
    if ((!isValue && edits.last.typingNow) || ownValue) {
      kept.add(field);
      if (!ownValue) {
        overwritten[field] = server[field];
      }
    } else {
      lost[field] = edits.last.changes[field];
    }
  }
  return (kept: kept, lost: lost, overwritten: overwritten);
}

/// 줄바꿈 모양(CRLF·LF)과 「없음·빈 글」을 가리지 않는 글 비교.
bool sameText(Object? a, Object? b) {
  String plain(Object? text) =>
      '${text ?? ''}'.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  return plain(a) == plain(b);
}

/// 값 비교: 목록·객체는 안의 값까지 비교하고 숫자는 값으로 비교한다 (배열 값은 바꾸지 않고 읽기만 한다).
bool deepEquals(Object? a, Object? b) {
  if (identical(a, b)) {
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      if (!deepEquals(a[i], b[i])) {
        return false;
      }
    }
    return true;
  }
  if (a is Map && b is Map) {
    if (a.length != b.length) {
      return false;
    }
    for (final key in a.keys) {
      if (!b.containsKey(key) || !deepEquals(a[key], b[key])) {
        return false;
      }
    }
    return true;
  }
  return a == b;
}
