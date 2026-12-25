/// 날짜·반복 화면의 크기 (원본 캡처 `29`~`40`, 2.625 배 화면이라 캡처 픽셀 ÷ 2.625) 와 색.
library;

import 'package:flutter/material.dart';

/// 창·카드의 좌우 안쪽 여백 (캡처의 42px).
const double datePadding = 16;

/// 달력 한 줄의 높이와 고른 날 원의 지름 (캡처 `29`: 114px·100px).
const double calendarRowHeight = 44;
const double calendarDaySize = 38;

/// 줄(「시간」·「반복」)의 높이 (캡처 `30c`: 131px).
const double dateRowHeight = 50;

/// 카드 모서리 (캡처의 32px).
const double dateCardRadius = 14;

/// 시트가 화면에서 차지할 수 있는 최대 높이 비율.
const double dateSheetMaxHeightFraction = 0.92;

/// 휠 한 칸의 높이와 휠의 높이 (캡처 `40b`: 111px 간격, 다섯 칸).
const double wheelItemExtent = 42;
const double wheelHeight = 210;

/// 휠이 위아래로 눌리는 정도 (캡처 `43`: 가운데에서 이웃까지 42, 그다음까지 약 32)와 글자 색.
const double wheelDiameterRatio = 0.87;
const double wheelSqueeze = 1.3;
const Color wheelCenterColor = Color(0xFF3A3A3A);
const Color wheelSideColor = Color(0xFF9A9A9A);

/// 빠른 지정 팝업·프리셋 창·종료 창의 최대 폭 (캡처 `31`: 966px).
const double dateDialogWidth = 368;

/// 옅은 회차 표시의 바탕 (캡처 `30c`).
const Color repeatDayBackground = Color(0xFFE7EAF8);

/// 흐린 글자(요일 머리글·고를 수 없는 날·값 없음).
const Color dateFaintColor = Color(0xFFABABAB);

/// 시트 아래 「삭제」의 색.
const Color dateDeleteColor = Color(0xFFE03131);

/// 빠른 지정 팝업의 못 누르는 그림 (캡처 `31`).
const Color quickDisabledColor = Color(0xFFBABABA);

/// 지난 날을 골랐을 때의 동그라미 (캡처 `63`).
const Color calendarPastSelectedColor = Color(0xFFE13E39);

/// 잠긴 값의 투명도 (캡처 `34`).
const double lockedOpacity = 0.45;

/// 창의 좌우 여백과 모서리 (캡처 `33`·`41`: 57px·53px).
const double dialogSideMargin = 21.5;
const double dialogRadius = 20;

/// 시트·사용자 설정의 줄 글자 (캡처 `30c`·`36`).
const double dateRowFontSize = 16;

/// 꺼진 스위치의 손잡이·트랙 (캡처 `37`·`69`).
const Color switchThumbColor = Color(0xFFEDEFF6);
const Color switchTrackColor = Color(0xFFDFDFDF);

/// 시계판 바탕 (캡처 `33`).
const Color dialBackground = Color(0xFFF7F9FE);

/// 값이 없는 날짜 시트 줄의 그림 색 (캡처 29·55).
const Color dateRowIconColor = Color(0xFF717171);
