import 'package:flutter/material.dart';

/// 앱 글꼴 — Noto Sans KR 400·500·700 (SIL OFL 1.1, 출처는 assets/fonts/NotoSansKR/SOURCE.md). Q36 결정.
const String appFontFamily = 'NotoSansKR';

/// 원본 캡처에서 잰 색 (`03-inbox`·`02-menu`, 계약 6장). 값은 캡처의 한 점을 읽은 것이다.
/// 주색(단추·「+」·날짜 글자).
const Color appPrimaryColor = Color(0xFF4772FA);

/// 화면 바탕.
const Color appPageBackground = Color(0xFFF2F4F9);

/// 그룹 및 정렬 창·「스마트 목록에 표시」 선택 창 뒤의 가림막. 캡처 `09b-sort-panel`·`21b-list-smart-option` 에서 바탕 (242,244,249) 이
/// (195,196,200) 으로 보여 검정 투명도 약 19.6% 다 (Flutter 기본 가림막은 54% 라 훨씬 어둡다). 다른 창의 가림막은 캡처로 확인한 것만 바꾼다.
const Color sortPanelScrimColor = Color(0x32000000);

/// 상세 시트·팝업 뒤의 가림막. 캡처 `12-detail-text` 에서 바탕 (242,244,249) 이 (160,161,165) 정도로 보여 검정 투명도 약 34% 다.
const Color detailScrimColor = Color(0x57000000);

/// 상세 위에 뜨는 팝업·창 (원본 캡처 `16`·`17`·`17b`·`18`·`19`, 계약 6장). 값은 캡처의 한 점을 읽은 것이다.
/// ⋮ 시트·이동 시트 바탕 (247), 시트의 검색 칸·태그 입력 칸 (240), 「태그 추가」 창의 입력 칸 (248), 뒤 가림막(흰 바탕이 204 = 검정 20%).
const Color popupSheetBackground = Color(0xFFF7F7F7);
const Color popupFieldBackground = Color(0xFFF0F0F0);
const Color popupDialogFieldBackground = Color(0xFFF8F8F8);
const Color popupScrimColor = Color(0x33000000);

/// 태그 후보 카드의 그림자.
const Color popupShadowColor = Color(0x1F000000);

/// 팝업·창의 본문 글자, 흐린 아이콘·폴더 글자, ⋮ 의 고정 타일 아이콘(캡처 `19` 의 주황 노랑).
const Color popupTextColor = Color(0xFF222222);
const Color popupIconColor = Color(0xFF858585);
const Color popupPinIconColor = Color(0xFFFFB200);

/// 메뉴 바탕·고른 줄·글자·개수 글자.
const Color menuBackground = Color(0xFF232C57);
const Color menuSelectedBackground = Color(0xFF293565);
const Color menuTextColor = Colors.white;
const Color menuCountColor = Color(0xFF7B809A);

/// 메뉴 줄(기본함·Personal·「추가」 등) 글자 크기. 4A-1 3회차에 우리 글자가 원본 캡처(`02-menu`)보다 약 15~25% 컸다
/// (「기본함」 폭 58 vs 49, 「Personal」 90 vs 71, 반 크기 그림) — 16 의 0.845 배(0.92~1.08 안으로 들어오는 위쪽)와 0.789 배 사이인 13 으로 줄였다.
/// 줄 높이(아이콘 24 + 위아래 여백)·아이콘·개수 글자(15)·글자 시작 x 는 그대로다 (4A-2 권장 수정 2, 계약 A62).
const double menuLineFontSize = 13;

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
