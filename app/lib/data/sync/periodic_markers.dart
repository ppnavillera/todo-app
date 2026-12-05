/// 주기 당겨오기 작업의 logcat 표지 접두 (3C 계약 「공통 약속」). 디버그 apk 에서 `debugPrint` 는 태그 `flutter` 로 나온다.
/// 값·제목·토큰은 표지에 쓰지 않는다. `end error` 줄에만 예외 클래스 이름과 SQLite 결과 코드 숫자를 붙일 수 있다(사람 허락 2026-12-05, `describePullError`). 이 표지를 쓰는 곳: `background_pull.dart`(start·end), `session_link.dart`(session main|storage).
const String periodicPullTag = '[sync-periodic-pull]';
