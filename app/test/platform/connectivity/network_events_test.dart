import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/platform/connectivity/recovery_events.dart';

/// 연결 종류가 바뀔 때의 「네트워크 바뀜」 판정 (00 §8.1 「네트워크 복구」, Q68·Q75). 순수 함수·변환이라 VM·Chrome 둘 다에서 돈다.
const Set<Object> _none = {};
const Set<Object> _wifi = {'wifi'};
const Set<Object> _mobile = {'mobile'};

/// 상태 목록(각 상태 = 연결 종류 목록)을 이벤트로 흘려 나온 이벤트를 모은다. [first] 는 현재 상태 조회로 들어오는 첫 값.
Future<List<NetworkEvent>> _run(
  List<String> first,
  List<List<String>> events,
) async {
  final changes = StreamController<List<String>>();
  final out = <NetworkEvent>[];
  final sub = networkEvents<List<String>>(
    changes: changes.stream,
    current: () async => first,
    typesOf: (state) => {
      for (final t in state)
        if (t != 'none') t,
    },
  ).listen(out.add);
  await pumpEventQueue();
  for (final e in events) {
    changes.add(e);
    await pumpEventQueue();
  }
  await sub.cancel();
  await changes.close();
  return out;
}

void main() {
  group('00 §8.1 Q75 classifyNetworkChange (순수 판정)', () {
    test('§8.1 Q75 첫 값(이전 없음)은 이벤트가 아니다', () {
      expect(classifyNetworkChange(previous: null, current: _wifi), isNull);
      expect(classifyNetworkChange(previous: null, current: _none), isNull);
    });

    test('§8.1 Q75 같은 연결 종류 목록이 또 오면 무시한다 (중복 이벤트)', () {
      expect(classifyNetworkChange(previous: _wifi, current: {'wifi'}), isNull);
      expect(classifyNetworkChange(previous: _none, current: _none), isNull);
    });

    test('§8.1 Q75 mobile → wifi 는 네트워크 바뀜(changed)', () {
      expect(
        classifyNetworkChange(previous: _mobile, current: _wifi),
        NetworkEvent.changed,
      );
      expect(
        classifyNetworkChange(previous: _wifi, current: _mobile),
        NetworkEvent.changed,
      );
    });

    test('§8.1 Q68 연결 없음 → 연결됨은 여전히 복구(recovered)', () {
      expect(
        classifyNetworkChange(previous: _none, current: _mobile),
        NetworkEvent.recovered,
      );
      expect(
        classifyNetworkChange(previous: _none, current: {'wifi', 'vpn'}),
        NetworkEvent.recovered,
      );
    });

    test('§8.1 Q75 연결됨 → 연결 없음은 보낼 것이 없으니 이벤트가 아니다', () {
      expect(classifyNetworkChange(previous: _wifi, current: _none), isNull);
    });

    test('§8.1 Q75 종류가 여럿인 목록은 순서가 달라도 같은 집합이라 무시, 하나가 더하거나 빠지면 바뀜', () {
      expect(
        classifyNetworkChange(
          previous: {'wifi', 'vpn'},
          current: {'vpn', 'wifi'},
        ),
        isNull,
      );
      expect(
        classifyNetworkChange(previous: _wifi, current: {'wifi', 'vpn'}),
        NetworkEvent.changed,
      );
      expect(
        classifyNetworkChange(previous: {'wifi', 'mobile'}, current: _wifi),
        NetworkEvent.changed,
      );
    });
  });

  group('00 §8.1 Q75 networkEvents (상태열 → 이벤트)', () {
    test(
      '§8.1 Q75 [mobile] 뒤 [wifi] → changed 1번, 복구 없음 (표지는 복구일 때만 남는다)',
      () async {
        expect(
          await _run(
            ['mobile'],
            [
              ['wifi'],
            ],
          ),
          [NetworkEvent.changed],
        );
      },
    );

    test('§8.1 Q75 같은 목록 [wifi] 가 연달아 와도 이벤트 0 (요청을 여러 번 끊지 않는다)', () async {
      expect(
        await _run(
          ['wifi'],
          [
            ['wifi'],
            ['wifi'],
            ['wifi'],
          ],
        ),
        isEmpty,
      );
    });

    test(
      '§8.1 Q68·Q75 비행기 모드를 끈 순서 none → [mobile] → [wifi] 는 복구 1번 뒤 changed 1번',
      () async {
        expect(
          await _run(
            ['none'],
            [
              ['mobile'],
              ['wifi'],
            ],
          ),
          [NetworkEvent.recovered, NetworkEvent.changed],
        );
      },
    );

    test('§8.1 Q75 연결됨 → none 은 이벤트 없음, 그 뒤 다시 연결되면 복구', () async {
      expect(
        await _run(
          ['wifi'],
          [
            ['none'],
            ['wifi'],
          ],
        ),
        [NetworkEvent.recovered],
      );
    });

    test(
      '§8.1 Q75 첫 값은 이벤트가 아니다: 연결된 채 켠 앱(조회 [wifi] → 이벤트 [wifi])은 이벤트 0',
      () async {
        expect(
          await _run(
            ['wifi'],
            [
              ['wifi'],
            ],
          ),
          isEmpty,
        );
      },
    );

    test('§8.1 Q75 종류 여럿의 목록이 순서만 바뀌어 오면 무시, 종류가 바뀌면 changed', () async {
      expect(
        await _run(
          ['wifi', 'vpn'],
          [
            ['vpn', 'wifi'],
            ['mobile', 'vpn'],
          ],
        ),
        [NetworkEvent.changed],
      );
    });
  });
}
