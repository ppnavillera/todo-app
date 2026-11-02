# 할일앱 (Flutter: 웹 + 안드로이드)

개발 규칙은 저장소 맨 위 `CLAUDE.md`, 구조와 단계는 `docs/B-flutter.md` 를 본다.

```sh
flutter run -d chrome                         # 웹
flutter run -d emulator-5554                  # 안드로이드 에뮬레이터
flutter analyze && flutter test               # 검사
flutter test --platform chrome test/core      # 공통 규칙을 Chrome 에서
./tool/build_web_db_assets.sh                 # 웹 drift 파일 다시 만들기
```
