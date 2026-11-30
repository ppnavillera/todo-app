/// 실시간 채널의 `system` 메시지 해석 (00 §8.1 구독 신호). 플러그인을 가져오지 않는 순수 함수.
///
/// 서버는 가입 응답(`phx_reply`) 뒤에 postgres 변경 구독을 따로 준비하고, 준비되면 이 채널에
/// `{"message":"Subscribed to PostgreSQL","status":"ok","extension":"postgres_changes","channel":…}` 꼴의
/// `system` 메시지를 보낸다(3B 검수 1회차에 웹소켓 프레임으로 확인). 이 메시지가 오기 전에 커밋된 변경은 신호가 오지 않는다.
/// 문구(`message`)는 보지 않고 `status`·`extension` 만 본다. `status` 가 `error` 인 메시지는 SDK 가 채널 오류로 따로 알린다.
library;

/// [payload] 가 「postgres 변경 구독이 준비됐다」는 `system` 메시지이면 true.
bool isPostgresChangesReady(Object? payload) {
  if (payload is! Map) {
    return false;
  }
  return payload['status'] == 'ok' && payload['extension'] == 'postgres_changes';
}
