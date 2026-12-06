/// 연결을 여는 쪽(별도 isolate)의 스레드를 CPU 를 쓰지 않고 잠깐 멈춘다 (B-flutter §4.3, 00 §8.1, Q71 (1)). 플랫폼 분기는 이 폴더에서만 한다 (CLAUDE.md §3).
///
/// 안드로이드·VM(`dart:io`): `sleep` 으로 쉰다. 웹: 이 함수는 불리지 않는다(WAL 전환 재시도는 네이티브 연결 `setup` 에서만 돈다) — 아무것도 하지 않는다.
/// 웹 빌드에 `dart:io`·`dart:ffi` 가 끌려 들어가지 않도록 `dart.library.io` 로 갈라 둔다.
library;

export 'blocking_pause_stub.dart' if (dart.library.io) 'blocking_pause_io.dart';
