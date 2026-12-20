import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:url_launcher/url_launcher.dart';

import 'link_opener_port.dart';

/// 실제로 여는 함수 (시험이 가짜로 바꾼다).
typedef LaunchFunction = Future<bool> Function(Uri uri);

/// 첨부 열기 전용 구현 (CLAUDE.md §8 `url_launcher` 허락 줄): 서명 주소 하나를 안드로이드는 `LaunchMode.externalApplication`
/// (기기의 브라우저·뷰어), 웹은 `webOnlyWindowName: '_blank'` (새 탭)로 연다. `canLaunchUrl` 은 쓰지 않는다.
/// 주소(토큰 포함)를 로그·예외·`print` 에 남기지 않는다 — 어떤 오류든 삼키고 false 만 돌려준다.
class PluginLinkOpener implements LinkOpenerPort {
  const PluginLinkOpener({LaunchFunction launch = _launchDefault})
    : _launch = launch;

  final LaunchFunction _launch;

  static Future<bool> _launchDefault(Uri uri) => kIsWeb
      ? launchUrl(uri, webOnlyWindowName: '_blank')
      : launchUrl(uri, mode: LaunchMode.externalApplication);

  @override
  Future<bool> open(Uri uri) async {
    try {
      return await _launch(uri);
    } on Object {
      // 열 앱이 없음(ACTIVITY_NOT_FOUND)·막힘·그 밖의 오류. 오류 객체에 주소가 들어 있을 수 있어 버린다.
      return false;
    }
  }
}
