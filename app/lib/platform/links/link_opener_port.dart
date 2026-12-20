/// 주소 열기 포트 (spec §5.8 첨부 열기, 4B-3 단계 3). **순수 Dart 인터페이스** — `url_launcher` 는 이 폴더의
/// `link_opener_plugin.dart` 만 가져온다 (CLAUDE.md §8 의 허락: 첨부 열기 전용, 서명 주소 하나).
library;

abstract interface class LinkOpenerPort {
  /// [uri] 를 연다. 열 수 있었으면 true. **예외를 던지지 않는다** — 안드로이드에서 열 앱이 없어 나는
  /// `PlatformException(ACTIVITY_NOT_FOUND)` 를 포함해 어떤 오류든 false 로 바꿔 돌려준다 (C1).
  ///
  /// 웹은 새 탭을 `noopener` 로 열어 결과 창을 알 수 없으므로 팝업이 막혀도 true 를 돌려줄 수 있다 (Q131, 알려진 한계).
  Future<bool> open(Uri uri);
}
