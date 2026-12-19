import 'package:flutter/services.dart';

/// 브라우저의 오른쪽 클릭 메뉴를 끈다. 앱이 오른쪽 클릭을 직접 받는다 (메뉴 항목의 길게 누르기 메뉴).
Future<void> disableBrowserContextMenu() =>
    BrowserContextMenu.disableContextMenu();
