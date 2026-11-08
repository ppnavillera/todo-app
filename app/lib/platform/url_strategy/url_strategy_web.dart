import 'package:flutter_web_plugins/url_strategy.dart';

/// 웹: 주소를 `#/` 없는 경로 방식으로 쓴다. `runApp` 전에 한 번 부른다.
void configureUrlStrategy() {
  usePathUrlStrategy();
}
