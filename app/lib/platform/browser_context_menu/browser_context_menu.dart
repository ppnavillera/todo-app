/// 웹에서 마우스 오른쪽 클릭 때 브라우저 메뉴 대신 앱 메뉴가 나오게 한다 (ITEM-119). 다른 플랫폼은 아무것도 하지 않는다.
library;

export 'browser_context_menu_stub.dart'
    if (dart.library.js_interop) 'browser_context_menu_web.dart';
