import 'package:flutter/material.dart';

/// 앱 글꼴 — Noto Sans KR 400·500·700 (SIL OFL 1.1, 출처는 assets/fonts/NotoSansKR/SOURCE.md). Q36 결정.
const String appFontFamily = 'NotoSansKR';

/// 앱 테마. 4A-1 단계 0 에서 글꼴을 등록했다. 색(원본의 파랑, 메뉴 남색)은 화면과 함께 바꾼다.
ThemeData buildAppTheme() =>
    ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true, fontFamily: appFontFamily);
