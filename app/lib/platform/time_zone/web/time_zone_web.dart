import 'dart:js_interop';

@JS('Intl.DateTimeFormat')
extension type _DateTimeFormat._(JSObject _) implements JSObject {
  external factory _DateTimeFormat();
  external _ResolvedOptions resolvedOptions();
}

extension type _ResolvedOptions(JSObject _) implements JSObject {
  external String? get timeZone;
}

/// 웹: 브라우저가 쓰는 IANA 시간대 이름. 읽지 못하면 null.
Future<String?> readDeviceTimeZoneName() async {
  try {
    return _DateTimeFormat().resolvedOptions().timeZone;
  } catch (_) {
    return null;
  }
}
