/// 동기화 엔진이 서버를 부르는 얇은 인터페이스 (00 §5, §7, §8). 엔진은 이것만 안다.
///
/// 실제 구현은 `supabase_remote.dart`, 테스트는 메모리 가짜를 쓴다 (sync-contract §1.3).
library;

/// 서버와 로컬이 주고받는 행. 키는 서버 열 이름 그대로(snake_case)이고 값은 JSON 값이다
/// (시각은 서버가 준 문자열, 배열은 리스트).
typedef JsonRow = Map<String, Object?>;

/// 서버 호출 실패. 엔진이 일시 오류와 영구 오류를 가르는 데 쓴다 (Q28).
class RemoteException implements Exception {
  const RemoteException({this.status, required this.message, this.isNetwork = false});

  /// 네트워크가 끊겨 서버에 닿지 못했다 (시간 초과 포함).
  const RemoteException.network([String detail = 'network']) : this(message: detail, isNetwork: true);

  /// HTTP 상태. 알 수 없으면 null.
  final int? status;

  /// 서버 오류 메시지. 트리거·RPC 오류는 spec §7.1 코드 문자열이다 (00 §7 「오류 대응」).
  final String message;

  final bool isNetwork;

  @override
  String toString() => 'RemoteException(status: $status, message: $message, network: $isNetwork)';
}

/// 실시간 구독 핸들.
abstract interface class SignalSubscription {
  Future<void> cancel();
}

abstract interface class Remote {
  /// 할 일 넣기 — 클라이언트가 만든 `id` 로 넣고 같은 ID 는 무시한다 (00 §5.3, §2.1, spec §7.1).
  /// [row] 에 `user_id` 를 넣지 않는다 (서버 기본값 = 로그인 사용자).
  Future<void> insertTask(JsonRow row);

  /// R4 `trash_tasks` — 휴지통으로 보내기 확정 (00 §5.2). [expectedVersions] 는 id → 로컬이 아는 version.
  Future<void> trashTasks({required List<String> taskIds, required Map<String, int> expectedVersions});

  /// 테이블(`lists`·`tasks`·`deletions`)의 변경분 읽기, `(changed_at, id)` 순서, 최대 [limit] 행 (00 §8.2).
  ///
  /// - [changedAfter]: `changed_at > 이 값` (엄격). null 이면 하한 없음.
  /// - [afterChangedAt]·[afterId]: 앞 쪽의 마지막 행. `(changed_at, id)` 가 이 쌍보다 큰 행만 (이어 읽기).
  /// 시각 값은 서버가 준 문자열이거나 마이크로초가 보존된 문자열이다.
  Future<List<JsonRow>> fetchChanges(
    String table, {
    String? changedAfter,
    String? afterChangedAt,
    String? afterId,
    required int limit,
  });

  /// 실시간 신호 구독 (00 §8.1). `lists`·`tasks`·`deletions` 의 변경을 [onSignal] 로 **내용 없이** 알린다.
  /// 구독이 (재)연결되면 [onConnected] 를 부른다.
  SignalSubscription subscribeSignals({required void Function() onSignal, required void Function() onConnected});
}
