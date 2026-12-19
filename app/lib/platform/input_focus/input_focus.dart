/// 단추를 누른 뒤 글 칸이 다시 이어 칠 수 있게 포커스를 돌려주는 플랫폼 구현. 플랫폼 분기는 이 폴더에서만 한다 (CLAUDE.md §3).
///
/// 웹(접근성 켠 모드): 화면 속 단추를 누르는 순간 브라우저의 포커스가 입력 요소(INPUT)를 떠나 화면(FLUTTER-VIEW)으로 가는데, Flutter 쪽 칸은
/// 여전히 포커스를 가진 줄 알아 `requestFocus()` 만으로는 이어 치는 글자가 칸에 들어가지 않는다 (4B-2 검수 1회차 필수 수정 1).
/// 웹이 아닌 플랫폼(안드로이드)과 테스트: 단추가 포커스를 가져가지 않으므로 `requestFocus()` 한 번이다.
library;

export 'input_focus_stub.dart'
    if (dart.library.js_interop) 'web/input_focus_web.dart';
