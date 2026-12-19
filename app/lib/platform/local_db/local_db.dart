/// 로컬 DB 를 열 때 플랫폼에서 알게 되는 것 (B-flutter §4.3, ITEM-110). 플랫폼 분기는 이 폴더에서만 한다 (CLAUDE.md §3).
///
/// 웹: drift 가 고른 저장 방식이 메모리(`inMemory`)이면 [onInMemory] 를 부른다 (브라우저가 영속 저장을 막은 경우).
/// 결과 타입은 `package:drift/wasm.dart` 에서 오므로 이 폴더의 `web/` 안에서만 가져온다.
/// 안드로이드·VM 은 늘 영속이라 아무것도 하지 않는다.
library;

export 'local_db_stub.dart'
    if (dart.library.js_interop) 'web/local_db_web.dart';
