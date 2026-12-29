/// 엔진이 화면에 알리는 안내 (00 §8.3, 단계 5 22번). 화면 연결은 받은편지함 화면이 한다.
library;

/// 안내 종류.
enum SyncNoticeKind {
  /// 「다른 기기에서 바뀜」 — 같은 필드를 양쪽이 바꿨거나 RPC 가 충돌해 서버 값을 보여 준다 (00 §8.3).
  changedElsewhere,

  /// 「저장 못 함」 — 메모리 DB 모드에서 서버에 보내지 못해 로컬 변경을 되돌렸다 (B-flutter §4.3, Q62).
  saveFailed,

  /// 「삭제된 할 일이라 저장하지 못했습니다.」 — 날짜를 고르는 사이 그 할 일이 영구 삭제됐다 (2026-12-26 사람 결정).
  taskGone,

  /// 「목록이 없어져 받은편지함에 저장했습니다」 — 담을 목록이 없어진 할 일을 받은편지함에 저장했다 (00 §8.3, 3C).
  movedToInbox,

  /// 「%d개의 작업을 바꾸지 못했습니다.」 — 선택 모드의 일괄 동작에서 일부가 실패했다 (6A 결A14, 2026-12-26 사람 결정).
  bulkFailed,
}

/// 안내 하나.
class SyncNotice {
  const SyncNotice(this.kind, {this.table, this.rowId, this.code, this.count});

  /// [SyncNoticeKind.bulkFailed] 의 개수.
  final int? count;

  final SyncNoticeKind kind;

  /// 안내가 가리키는 행 (알 수 있을 때).
  final String? table;
  final String? rowId;

  /// 서버가 쓰기를 영구히 거절한 코드(spec §7.1, 예: `LIMIT_EXCEEDED`). 화면은 코드를 글자로 보이지 않고 문구 표(`core/errors/error_messages.dart`)로 바꾼다.
  /// 서버 거절이 아닌 안내(네트워크 실패로 되돌림 등)는 null.
  final String? code;

  @override
  String toString() =>
      'SyncNotice($kind, $table, $rowId, $code, $count)';
}
