import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/platform/connectivity/recovery_events.dart';

/// 가짜 연결 상태: 'none' 만 연결 없음이다 (플러그인 없이, VM·Chrome 둘 다). 'wifi'·'mobile' 은 서로 다른 연결 종류다.
Set<Object> _types(String state) => state == 'none' ? const {} : {state};

/// 복구(연결 없음 → 연결됨)만 센다. 종류가 바뀌는 `changed` 는 별도 테스트(`network_events_test.dart`)가 본다.
Stream<NetworkEvent> _recoveries({
  required Stream<String> changes,
  required Future<String> Function() current,
}) => networkEvents<String>(
  changes: changes,
  current: current,
  typesOf: _types,
).where((e) => e == NetworkEvent.recovered);

/// 복구 변환을 돌려 나온 복구 횟수를 센다. [query] 는 현재 상태 조회, [events] 는 구독 뒤 변화 이벤트.
Future<int> _count({
  required Future<String> Function() query,
  required List<Object> events,
}) async {
  final changes = StreamController<String>();
  var count = 0;
  final sub = _recoveries(
    changes: changes.stream,
    current: query,
  ).listen((_) => count++);
  await pumpEventQueue();
  for (final e in events) {
    if (e is String) {
      changes.add(e);
    } else {
      changes.addError(e);
    }
    await pumpEventQueue();
  }
  await sub.cancel();
  await changes.close();
  return count;
}

/// 조회가 끝나지 않는 경우: 상태열 전체가 이벤트로 온다 (플러그인이 구독 직후 현재 상태를 내보내는 갈래).
Future<String> _never() => Completer<String>().future;

/// 조회 실패.
Future<String> _fails() async => throw StateError('플랫폼 채널 없음');

void main() {
  group('00 §8.1 「네트워크 복구」 Q31·Q68 복구 변환: 상태열(첫 값부터)', () {
    // 계약 B8 의 상태열. 첫 값은 (가) 현재 상태 조회로, (나) 첫 이벤트로 들어오는 두 갈래에서 같은 결과여야 한다.
    const cases = <(List<String>, int)>[
      (['wifi'], 0),
      (['none', 'wifi'], 1),
      (['wifi', 'none', 'mobile'], 1),
      (['none', 'none', 'wifi'], 1),
      (['wifi', 'mobile'], 0),
      (['none'], 0),
      (['wifi', 'none'], 0),
    ];
    for (final (states, expected) in cases) {
      test('§8.1 Q68 $states → 복구 $expected (첫 값 = 현재 상태 조회)', () async {
        final first = states.first;
        expect(
          await _count(query: () async => first, events: states.sublist(1)),
          expected,
        );
      });
      test(
        '§8.1 Q68 $states → 복구 $expected (첫 값 = 구독 직후 첫 이벤트, 조회는 끝나지 않음)',
        () async {
          expect(await _count(query: _never, events: states), expected);
        },
      );
    }
  });

  group('00 §8.1 「네트워크 복구」 Q68 현재 상태 조회로 첫 값을 채움', () {
    test('§8.1 Q68 조회 none 뒤 이벤트 [wifi] → 복구 1 (끊긴 채 켠 앱이 처음 연결됨)', () async {
      expect(await _count(query: () async => 'none', events: ['wifi']), 1);
    });

    test('§8.1 Q68 조회 wifi 뒤 이벤트 [wifi] → 복구 0 (연결된 채 켠 앱)', () async {
      expect(await _count(query: () async => 'wifi', events: ['wifi']), 0);
    });

    test(
      '§8.1 Q68 이벤트 [wifi] 가 조회보다 먼저 오고 조회가 늦게 none → 복구 0 (늦은 조회는 버림)',
      () async {
        final query = Completer<String>();
        final changes = StreamController<String>();
        var count = 0;
        final sub = _recoveries(
          changes: changes.stream,
          current: () => query.future,
        ).listen((_) => count++);
        await pumpEventQueue();
        changes.add('wifi');
        await pumpEventQueue();
        query.complete('none');
        await pumpEventQueue();
        changes.add('wifi');
        await pumpEventQueue();
        expect(count, 0);
        await sub.cancel();
        await changes.close();
      },
    );

    test(
      '§8.1 Q68 조회가 먼저 none, 늦게 온 첫 이벤트도 none, 그 뒤 wifi → 복구 1 (표지가 두 번 나지 않음)',
      () async {
        expect(
          await _count(query: () async => 'none', events: ['none', 'wifi']),
          1,
        );
      },
    );

    test('§8.1 Q68 조회 실패 → 예외 없이 이후 값으로 계속 ([none, wifi] 이면 1)', () async {
      expect(await _count(query: _fails, events: ['none', 'wifi']), 1);
    });

    test('§8.1 Q68 조회가 동기로 던져도 예외 없이 이후 값으로 계속', () async {
      expect(
        await _count(
          query: () => throw StateError('동기 실패'),
          events: ['none', 'wifi'],
        ),
        1,
      );
    });

    test('§8.1 Q68 스트림에 오류가 섞여도 예외로 번지지 않고 이후 값은 계속 처리한다', () async {
      expect(
        await _count(
          query: () async => 'none',
          events: [
            StateError('채널 오류'),
            'wifi',
            StateError('또'),
            'none',
            'mobile',
          ],
        ),
        2,
      );
    });

    test(
      '§8.1 Q68 끊긴 동안 연결이 흔들리면(none → wifi → none → wifi) 전환마다 복구 1 (합 2)',
      () async {
        expect(
          await _count(
            query: () async => 'none',
            events: ['wifi', 'none', 'wifi'],
          ),
          2,
        );
      },
    );

    test('§8.1 Q68 구독을 끊은 뒤 늦게 온 조회 결과는 아무것도 내보내지 않는다', () async {
      final query = Completer<String>();
      final changes = StreamController<String>();
      var count = 0;
      final sub = _recoveries(
        changes: changes.stream,
        current: () => query.future,
      ).listen((_) => count++);
      await pumpEventQueue();
      await sub.cancel();
      query.complete('none');
      await pumpEventQueue();
      expect(count, 0);
      expect(changes.hasListener, isFalse, reason: '구독을 끊으면 원천 구독도 끊는다');
      await changes.close();
    });
  });
}
