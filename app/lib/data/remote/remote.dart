/// 동기화 엔진이 서버를 부르는 얇은 인터페이스 (00 §5, §7, §8). 엔진은 이것만 안다.
///
/// 실제 구현은 `supabase_remote.dart`, 테스트는 메모리 가짜를 쓴다 (sync-contract §1.3).
library;

import 'dart:typed_data';

/// 서버와 로컬이 주고받는 행. 키는 서버 열 이름 그대로(snake_case)이고 값은 JSON 값이다
/// (시각은 서버가 준 문자열, 배열은 리스트).
typedef JsonRow = Map<String, Object?>;

/// 서버 호출 실패. 엔진이 일시 오류와 영구 오류를 가르는 데 쓴다 (Q28).
class RemoteException implements Exception {
  const RemoteException({
    this.status,
    required this.message,
    this.isNetwork = false,
    this.details,
    this.code,
  });

  /// 네트워크가 끊겨 서버에 닿지 못했다 (시간 초과 포함).
  const RemoteException.network([String detail = 'network'])
    : this(message: detail, isNetwork: true);

  /// HTTP 상태. 알 수 없으면 null.
  final int? status;

  /// 서버 오류 메시지. 트리거·RPC 오류는 spec §7.1 코드 문자열이다 (00 §7 「오류 대응」).
  final String message;

  final bool isNetwork;

  /// PostgREST `details` (JSON 문자열). `VERSION_CONFLICT` 는 현재 서버 행, `LIMIT_EXCEEDED` 는 `limit`·`attempted` (00 §7).
  final String? details;

  /// PostgREST 오류 코드 그대로 (`PT409`, 유일 제약 위반 `23505` 등). 상태를 알 수 없어도 남는다.
  final String? code;

  @override
  String toString() =>
      'RemoteException(status: $status, message: $message, network: $isNetwork)';
}

/// 실시간 구독 핸들.
abstract interface class SignalSubscription {
  Future<void> cancel();
}

abstract interface class Remote {
  // ── 읽기 (00 §7 「읽기」 줄, §8.2) ─────────────────────────────────────

  /// 행 하나 읽기 (`GET /tasks/{id}`, 0행 재조회, RPC 충돌 때 서버 행 되받기). RLS 로 안 보이거나 없으면 null.
  Future<JsonRow?> fetchRow(String table, String id);

  /// 삭제 기록(`deletions`)에 이 행이 있는가. 영구 삭제된 것을 거절된 쓰기가 되살리지 않게 본다 (00 §8.3, 3C).
  Future<bool> hasDeletion(String table, String rowId);

  /// 내 프로필 읽기 (`GET /me` 의 `profiles` 쪽, 로컬 테이블은 없다 — Q59). 없으면 null.
  Future<JsonRow?> fetchProfile();

  // ── 일반 쓰기 (00 §5.3) ───────────────────────────────────────────────

  /// 일반 넣기 — 클라이언트가 만든 `id` 로 넣고 같은 ID 는 무시한다 (`on_conflict=id` + `resolution=ignore-duplicates`).
  /// [row] 에 `user_id` 를 넣지 않는다 (서버 기본값 = 로그인 사용자).
  Future<void> insertRow(String table, JsonRow row);

  /// `version` 조건 수정 (00 §5.3): `PATCH …?id=eq.<id>&version=eq.<기대>` + `return=representation`.
  /// 바뀐 행이 0이면 같은 ID 를 다시 읽어 구분한다 — 행이 보이면 `VERSION_CONFLICT`(상세에 서버 행), 안 보이면 `NOT_FOUND` (Q60).
  /// [changes] 에 `version`·`changed_at` 을 넣지 않는다 (서버 트리거가 올린다). 성공하면 서버가 돌려준 행(T7 보정 결과 포함).
  Future<JsonRow> updateRow(
    String table,
    String id, {
    required int expectedVersion,
    required JsonRow changes,
  });

  /// 여러 행 upsert, 요청 한 번 (`PUT /sort-orders/{viewKey}`, 00 §5.3 「한 요청은 원자적」).
  /// 충돌 키는 서버의 유일 제약 [onConflict] 이고 `resolution=merge-duplicates`. 본문에 `id` 를 넣지 않는다 (Q59).
  Future<void> upsertRows(
    String table,
    List<JsonRow> rows, {
    required String onConflict,
  });

  /// 행 지우기 (`DELETE /rest/v1/<table>?id=eq.<id>`, `version` 조건 없음). `/list-groups` 지우기용 (Q66 임시).
  Future<void> deleteRow(String table, String id);

  /// RPC 호출 (00 §5.2 R1~R15). 이름·인자는 `rpc_calls.dart` 의 [RpcCall] 이 만든다. 돌려받은 JSON 그대로.
  Future<Object?> rpc(String name, JsonRow args);

  /// E1 탈퇴 (00 §5.2, §7 `DELETE /me`). 서버 함수는 스프린트 9 에서 만든다 — 지금은 호출 모양만 있다 (Q64 임시: 함수 이름 `delete-account`).
  Future<void> deleteAccount();

  // ── 1T 부터 있던 것 ───────────────────────────────────────────────────

  /// 할 일 넣기 — 클라이언트가 만든 `id` 로 넣고 같은 ID 는 무시한다 (00 §5.3, §2.1, spec §7.1).
  /// [row] 에 `user_id` 를 넣지 않는다 (서버 기본값 = 로그인 사용자).
  Future<void> insertTask(JsonRow row);

  /// R4 `trash_tasks` — 휴지통으로 보내기 확정 (00 §5.2). [expectedVersions] 는 id → 로컬이 아는 version.
  Future<void> trashTasks({
    required List<String> taskIds,
    required Map<String, int> expectedVersions,
  });

  /// 테이블(당겨오는 14개, `table_keys.dart`)의 변경분 읽기, `(changed_at, 키)` 순서, 최대 [limit] 행 (00 §8.2).
  /// 키는 `id` 이고 `plan_limits` 만 `plan` 이다 (Q59). 행을 거르지 않는다 (완료·포기·삭제 표시 행도 모두 받는다).
  ///
  /// - [changedAfter]: `changed_at > 이 값` (엄격). null 이면 하한 없음.
  /// - [afterChangedAt]·[afterId]: 앞 쪽의 마지막 행. `(changed_at, 키)` 가 이 쌍보다 큰 행만 (이어 읽기). [afterId] 는 키 값이다.
  /// 시각 값은 서버가 준 문자열이거나 마이크로초가 보존된 문자열이다.
  Future<List<JsonRow>> fetchChanges(
    String table, {
    String? changedAfter,
    String? afterChangedAt,
    String? afterId,
    required int limit,
  });

  /// 테이블에서 RLS 로 보이는 행의 가장 최근 `changed_at` (서버가 준 문자열). 행이 없으면 null.
  /// 첫 당겨오기가 `deletions` 의 기준점을 잡을 때 쓴다 (00 §8.2-3).
  Future<String?> fetchLatestChangedAt(String table);

  /// 실시간 신호 구독 (00 §8.1). `signalTables`(13개)의 변경을 [onSignal] 로 **내용 없이** 알린다.
  /// 구독이 (재)연결되면(가입 응답) [onConnected] 를 부른다.
  /// 서버가 postgres 변경 구독을 확인하면(`system` 메시지) [onReady] 를 부른다. 가입 응답은 이 확인보다 먼저 오므로
  /// 그 사이에 커밋된 변경은 신호가 오지 않는다 — 받는 쪽은 [onReady] 때 다시 당겨와 메운다 (3B 검수 1회차).
  SignalSubscription subscribeSignals({
    required void Function() onSignal,
    required void Function() onConnected,
    required void Function() onReady,
  });

  // ── 첨부 저장소 (00 §2.2·§3, 4B-3) ────────────────────────────────────

  /// 비공개 버킷 `attachments` 의 [path](`{user_id}/{task_id}/{id}`)에 객체를 올린다. 정책에 update 가 없어 덮어쓰기(upsert)를 하지 않는다.
  /// 오류 메시지에 주소·파일 내용을 싣지 않는다.
  Future<void> uploadAttachmentObject(
    String path,
    Uint8List bytes,
    String contentType,
  );

  /// [path] 의 짧은 서명 주소를 만든다 ([seconds] 뒤 만료). 돌려준 문자열은 토큰을 담으므로 로그·예외에 남기지 않는다.
  Future<String> createAttachmentUrl(String path, int seconds);

  /// 객체들을 지운다 (올리기 실패 보상·스프린트 6 의 R6 경로 처리). 없는 객체는 무시된다.
  Future<void> removeAttachmentObjects(List<String> paths);

  // ── 연결 (00 §8.1, Q74) ───────────────────────────────────────────────

  /// 진행 중인 요청을 모두 끊고(일시 오류로 끝남) HTTP 연결 묶음을 새로 만든다. 이 뒤의 요청은 옛 연결을 다시 쓰지 않는다.
  /// 네트워크 복구 신호와 요청 시간 제한(`remoteRequestTimeoutMs`) 때 부른다 — 끊기기 전에 열어 둔 연결에 걸린 요청 대책.
  void resetConnections();

  /// 이 원격을 다 썼다 (세션 닫기). 진행 중인 요청을 끊고 연결 묶음을 닫는다. 이 뒤의 요청은 일시 오류로 끝난다.
  void close();
}
