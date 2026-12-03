import 'dart:async';

/// 네트워크 이벤트의 종류 (00 §8.1 「네트워크 복구」, Q68·Q75).
enum NetworkEvent {
  /// 「연결 없음」 → 「연결됨」 (Q68). 복구 표지를 남기는 것은 이것뿐이다.
  recovered,

  /// 연결된 채 연결 종류가 바뀜 (예: `mobile` → `wifi`, Q75). 옛 연결로 나간 요청이 끊기므로 복구와 같이 처리하되
  /// 복구 표지는 남기지 않는다.
  changed,
}

/// 연결 종류 집합 둘을 견주어 어떤 이벤트인지 가른다 (Q68·Q75). 순수 함수다.
///
/// [previous] 가 null 이면 첫 값이다(이벤트 아님). 집합이 비어 있으면 「연결 없음」이다.
/// - 연결 없음 → 연결됨: [NetworkEvent.recovered]
/// - 연결됨 → 연결됨인데 집합이 다르다: [NetworkEvent.changed] (순서·중복은 집합이라 상관없다)
/// - 같은 집합(중복 이벤트), 연결됨 → 연결 없음, 연결 없음 → 연결 없음: 이벤트 아님(null)
NetworkEvent? classifyNetworkChange({
  required Set<Object>? previous,
  required Set<Object> current,
}) {
  if (previous == null) {
    return null;
  }
  final wasOffline = previous.isEmpty;
  final isOffline = current.isEmpty;
  if (wasOffline && !isOffline) {
    return NetworkEvent.recovered;
  }
  if (!wasOffline &&
      !isOffline &&
      !(previous.length == current.length && previous.containsAll(current))) {
    return NetworkEvent.changed;
  }
  return null;
}

/// 연결 상태 스트림 → 「네트워크 복구」·「네트워크 바뀜」 이벤트 (00 §8.1 당겨오는 때 「네트워크 복구」, Q31·Q68·Q75).
///
/// 순수 Dart 변환이다(플러그인을 모른다). 안드로이드 어댑터(`android/connectivity_android.dart`)가 `connectivity_plus` 의
/// 변화 스트림과 현재 상태 조회를 넣고, 단위 테스트는 가짜를 넣는다 (3B 계약 단계 2 의 5번, R9).
/// [typesOf] 는 상태에서 연결 종류 집합을 뽑는다(연결 없음 = 빈 집합). 판정은 [classifyNetworkChange] 한 곳이 한다.
///
/// **Q68 임시 처리(새로 정함)**:
/// - 복구 = 「연결 없음」 다음에 「연결 없음이 아닌 상태」가 오는 전환 1회.
/// - 「첫 값」은 구독을 시작할 때의 현재 상태이고 그 자체는 이벤트가 아니다. 변화 스트림을 **먼저** 구독하고 [current] 로
///   현재 상태를 조회한다. 조회 결과보다 변화 이벤트가 먼저 오면 조회 결과는 버린다(이벤트가 더 새 값).
///   그래서 끊긴 채 켠 앱이 처음 연결되는 것도 복구 1회이고, 연결된 채 켠 앱에는 이벤트가 없다.
/// - 조회 실패·스트림 오류는 삼킨다(이벤트 아님, 예외로 번지지 않음). 조회가 실패하면 첫 이벤트가 첫 값이다.
/// - 연결 상태는 서버 도달이 아니다. 복구 직후 당겨오기가 실패하면 엔진의 재시도 간격이 메운다.
///
/// **Q75 (2026-12-03 결정)**: 연결된 채 연결 종류 집합이 바뀌면(`mobile` → `wifi`) [NetworkEvent.changed] 를 낸다.
/// 연결 종류 목록이 이전과 같은 이벤트는 무시한다(중복 이벤트가 요청을 여러 번 끊지 않게). 끊기는 것(연결됨 → 없음)은
/// 이벤트가 아니다 — 보낼 것이 없다.
Stream<NetworkEvent> networkEvents<T>({
  required Stream<T> changes,
  required Future<T> Function() current,
  required Set<Object> Function(T state) typesOf,
}) {
  late final StreamController<NetworkEvent> controller;
  StreamSubscription<T>? subscription;
  Set<Object>? types; // null = 아직 첫 값이 없다
  var cancelled = false;

  void accept(T state) {
    if (cancelled) {
      return;
    }
    final now = typesOf(state);
    final event = classifyNetworkChange(previous: types, current: now);
    types = now;
    if (event != null) {
      controller.add(event);
    }
  }

  controller = StreamController<NetworkEvent>(
    onListen: () {
      subscription = changes.listen(accept, onError: (Object _) {});
      unawaited(
        Future<T>.sync(current).then(
          (state) {
            if (types == null) {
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
