// 이 파일은 VM 과 Chrome 둘 다에서 돈다. 웹·테스트용 스텁 파일만 가져온다
// (`android/`·`dart:isolate`·`workmanager` 를 전이로도 가져오지 않는다).
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/platform/background_sync/background_sync_api.dart';
import 'package:todo_app/platform/background_sync/background_sync_stub.dart';

/// 00 §8.1 「주기 작업」은 안드로이드 전용이다, B-flutter §1 workmanager (3C 계약 B11 끝 문장):
/// 웹·테스트의 `createBackgroundSync()` 는 아무것도 하지 않는다.
void main() {
  test(
    '§8.1 B11 웹·테스트 스텁: start 는 예외 없이 끝나고 아무것도 하지 않는다 (플러그인·이름 표·원격 접근 없음)',
    () async {
      final sync = createBackgroundSync();
      expect(sync, isA<BackgroundSync>());
      await expectLater(sync.start(), completes);
    },
  );

  test('§8.1 B11 웹·테스트 스텁: stop 은 start 없이도, 여러 번 불러도 예외 없이 끝난다', () async {
    final sync = createBackgroundSync();
    await expectLater(sync.stop(), completes);
    await sync.start();
    await expectLater(sync.stop(), completes);
    await expectLater(sync.stop(), completes);
  });

  test(
    '§8.1 B11 웹·테스트 스텁: start 를 여러 번 불러도 같다 (두 번 불러도 상태가 쌓이지 않는다)',
    () async {
      final sync = createBackgroundSync();
      await sync.start();
      await sync.start();
      await expectLater(sync.stop(), completes);
    },
  );
}
