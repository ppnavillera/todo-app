@TestOn('vm')
library;

import 'dart:async';
import 'dart:isolate';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/platform/background_sync/android/background_sync_android.dart';

/// 00 §6 세션, Q70, 3C 계약 B12 (다) W4: 안드로이드 구현이 이름 표(`IsolateNameServer`)에서 찾는 값은 `SendPort` 이고,
/// 순수 부분이 하는 「찾은 포트 == 지금 표의 포트」 비교는 실제 `SendPort` 비교다 — 같은 `ReceivePort` 의 포트면 같고 다시 등록된 새 포트면 다르다.
/// (Dart 문서: `SendPort` 의 `==` 는 「같은 `ReceivePort` 를 가리키는가」다.) 요청·응답은 원시 값(`SendPort`·`Map<String, String>`)만 주고받는다.
void main() {
  const channel = NameServerSessionChannel();
  const registry = NameServerSessionRegistry();
  final ports = <ReceivePort>[];

  ReceivePort newPort() {
    final port = ReceivePort();
    ports.add(port);
    return port;
  }

  tearDown(() {
    IsolateNameServer.removePortNameMapping(mainSessionPortName);
    for (final port in ports) {
      port.close();
    }
    ports.clear();
  });

  test('§6 Q70 이름이 없으면 lookup 은 null', () {
    expect(channel.lookup(), isNull);
  });

  test(
    '§6 Q70 R1 같은 포트는 lookup 끼리 ==, 다시 등록된 새 포트는 !=, 두 갈래 모두 실제 SendPort 비교',
    () {
      final first = newPort();
      expect(registry.register(first.sendPort), isTrue);
      final found = channel.lookup();
      expect(found, isA<SendPort>());
      expect(
        channel.lookup() == found,
        isTrue,
        reason: '같은 ReceivePort 를 가리키는 포트',
      );
      expect(found == first.sendPort, isTrue);
      // 본체가 다시 등록했다: 이름은 먼저 지우고 새 포트로 올라간다
      registry.remove();
      final second = newPort();
      expect(registry.register(second.sendPort), isTrue);
      expect(
        channel.lookup() == found,
        isFalse,
        reason: '새 ReceivePort 의 포트는 다르다',
      );
      expect(channel.lookup() == second.sendPort, isTrue);
    },
  );

  test('§6 Q70 이름이 이미 있으면 등록은 false (그래서 등록 전에 먼저 지운다)', () {
    expect(registry.register(newPort().sendPort), isTrue);
    expect(registry.register(newPort().sendPort), isFalse);
  });

  test(
    '§6 Q70 request: SendPort 하나를 보내고 Map<String, String> 응답을 받는다 (원시 값만)',
    () async {
      final server = newPort();
      server.listen((message) {
        if (message is SendPort) {
          message.send(<String, String>{
            'status': 'ok',
            'userId': 'u',
            'accessToken': 't',
          });
        }
      });
      registry.register(server.sendPort);
      final reply = await channel.request(
        channel.lookup()!,
        abandoned: Completer<void>().future,
      );
      expect(reply, {'status': 'ok', 'userId': 'u', 'accessToken': 't'});
    },
  );

  test(
    '§6 Q70 request: 응답이 없을 때 호출한 쪽이 포기하면 받는 포트가 닫히고 요청은 오류로 끝난다 (붙들지 않는다)',
    () async {
      final server = newPort(); // 듣기만 하고 답하지 않는다
      server.listen((_) {});
      registry.register(server.sendPort);
      final abandoned = Completer<void>();
      final pending = channel.request(
        channel.lookup()!,
        abandoned: abandoned.future,
      );
      final outcome = expectLater(pending, throwsA(isA<StateError>()));
      abandoned.complete();
      await outcome;
    },
  );
}
