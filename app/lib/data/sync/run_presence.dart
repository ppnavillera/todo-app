/// 「앱을 켠 동안 친 수정」을 가르는 표지 (00 §8.3 자동 저장 예외, Q179). 순수 Dart.
///
/// 자동 저장 항목에는 그 글을 친 실행(웹은 페이지, 안드로이드는 앱 프로세스의 엔진)의 ID 를 적는다. 같은 대기열을 다른 탭이
/// 보낼 수 있어 「내 ID 인가」만으로는 가를 수 없고, 그 실행이 아직 켜져 있는지를 본다.
library;

abstract interface class RunPresence {
  /// 이 실행의 ID (새로 켤 때마다 다르다).
  String get runId;

  /// [runId] 의 실행이 아직 켜져 있는가. 알 수 없으면 false: 견주는 쪽이라 글이 보관된다.
  Future<bool> isAlive(String runId);
}

/// 기본: 자기 실행만 켜져 있는 것으로 본다 (대기열을 함께 쓰는 다른 실행이 없는 안드로이드·시험, 잠금이 없는 브라우저).
class OwnRunOnly implements RunPresence {
  const OwnRunOnly(this.runId);

  @override
  final String runId;

  @override
  Future<bool> isAlive(String runId) async => runId == this.runId;
}
