/// 웹 주소 방식을 경로(path) 방식으로 둔다 (`/reset-password?code=…` 를 읽으려고).
/// 웹이 아니면 아무 일도 하지 않는다. 플랫폼 분기는 이 폴더에서만 한다 (CLAUDE.md §3).
library;

export 'url_strategy_stub.dart'
    if (dart.library.js_interop) 'url_strategy_web.dart';
