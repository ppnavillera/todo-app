import 'package:flutter/services.dart';

/// `MainActivity.kt` 의 채널 이름과 같아야 한다.
const MethodChannel timeZoneChannel = MethodChannel(
  'io.github.ppnavillera.halilapp/time_zone',
);

/// 안드로이드: `java.util.TimeZone.getDefault().id`. 채널이 없거나(화면 없는 백그라운드 실행) 실패하면 null.
Future<String?> readDeviceTimeZoneName() async {
  try {
    return await timeZoneChannel.invokeMethod<String>('getTimeZone');
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  }
}
