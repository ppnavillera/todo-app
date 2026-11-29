import 'dart:async';

/// 연결 상태 스트림 → 「네트워크 복구」 이벤트 (00 §8.1 당겨오는 때 「네트워크 복구」, Q31·Q68).
///
/// 순수 Dart 변환이다(플러그인을 모른다). 안드로이드 어댑터(`android/connectivity_android.dart`)가 `connectivity_plus` 의
/// 변화 스트림과 현재 상태 조회를 넣고, 단위 테스트는 가짜를 넣는다 (3B 계약 단계 2 의 5번, R9).
///
/// **Q68 임시 처리(새로 정함)**:
/// - 복구 = 「연결 없음」 다음에 「연결 없음이 아닌 상태」가 오는 전환 1회. 연결 종류가 바뀌는 것(`wifi` → `mobile`)이나
///   끊기는 것은 복구가 아니다.
/// - 「첫 값」은 구독을 시작할 때의 현재 상태이고 그 자체는 복구가 아니다. 변화 스트림을 **먼저** 구독하고 [current] 로
///   현재 상태를 조회한다. 조회 결과보다 변화 이벤트가 먼저 오면 조회 결과는 버린다(이벤트가 더 새 값).
///   그래서 끊긴 채 켠 앱이 처음 연결되는 것도 복구 1회이고, 연결된 채 켠 앱에는 복구가 없다.
/// - 조회 실패·스트림 오류는 삼킨다(복구 아님, 예외로 번지지 않음). 조회가 실패하면 첫 이벤트가 첫 값이다.
/// - 연결 상태는 서버 도달이 아니다. 복구 직후 당겨오기가 실패하면 엔진의 재시도 간격이 메운다.
Stream<void> recoveryEvents<T>({
  required Stream<T> changes,
  required Future<T> Function() current,
  required bool Function(T state) isOffline,
}) {
  late final StreamController<void> controller;
  StreamSubscription<T>? subscription;
  bool? offline; // null = 아직 첫 값이 없다
  var cancelled = false;

  void accept(T state) {
    if (cancelled) {
      return;
    }
    final now = isOffline(state);
    final before = offline;
    offline = now;
    if (before == true && !now) {
      controller.add(null);
    }
  }

  controller = StreamController<void>(
    onListen: () {
      subscription = changes.listen(accept, onError: (Object _) {});
      unawaited(
        Future<T>.sync(current).then(
          (state) {
            if (offline == null) {
              accept(state); // 이벤트가 아직 없으면 조회 결과가 첫 값이다
            }
          },
          onError: (Object _) {}, // 조회 실패: 첫 이벤트가 첫 값이 된다
        ),
      );
    },
    onCancel: () async {
      cancelled = true;
      await subscription?.cancel();
    },
  );
  return controller.stream;
}
