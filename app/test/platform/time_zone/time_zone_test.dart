@TestOn('vm')
library;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/platform/time_zone/android/time_zone_android.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void mock(Future<Object?> Function(MethodCall call)? handler) =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(timeZoneChannel, handler);

  tearDown(() => mock(null));

  test('00 §8.4 안드로이드 채널이 돌려준 시간대 이름을 그대로 읽는다', () async {
    mock(
      (call) async => call.method == 'getTimeZone' ? 'America/New_York' : null,
    );
    expect(await readDeviceTimeZoneName(), 'America/New_York');
  });

  test('00 §8.4 채널이 없거나 실패하면 null', () async {
    expect(await readDeviceTimeZoneName(), isNull);
    mock((call) async => throw PlatformException(code: 'x'));
    expect(await readDeviceTimeZoneName(), isNull);
  });
}
