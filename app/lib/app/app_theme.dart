import 'package:flutter/material.dart';

/// 앱 글꼴 — Noto Sans KR 400·500·700 (SIL OFL 1.1, 출처는 assets/fonts/NotoSansKR/SOURCE.md). Q36 결정.
const String appFontFamily = 'NotoSansKR';

/// 원본 캡처에서 잰 색 (`03-inbox`·`02-menu`, 계약 6장). 값은 캡처의 한 점을 읽은 것이다.
/// 주색(단추·「+」·날짜 글자).
const Color appPrimaryColor = Color(0xFF4772FA);

/// 화면 바탕.
const Color appPageBackground = Color(0xFFF2F4F9);

/// 메뉴 바탕·고른 줄·글자·개수 글자.
const Color menuBackground = Color(0xFF232C57);
const Color menuSelectedBackground = Color(0xFF293565);
const Color menuTextColor = Colors.white;
const Color menuCountColor = Color(0xFF7B809A);

/// 앱 테마 (원본의 파랑, 메뉴는 남색).
ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: appPrimaryColor).copyWith(primary: appPrimaryColor);
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    fontFamily: appFontFamily,
    scaffoldBackgroundColor: appPageBackground,
    appBarTheme: const AppBarTheme(backgroundColor: appPageBackground, surfaceTintColor: Colors.transparent),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: appPrimaryColor,
      foregroundColor: Colors.white,
      shape: CircleBorder(),
    ),
  );
}
