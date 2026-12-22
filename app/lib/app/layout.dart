/// 반응형 틀의 폭 기준과 크기 (B-flutter §4.4, 계약 단계 3). 이름 있는 상수로만 쓴다.
library;

import 'package:flutter/painting.dart' show Color;

/// 이 폭(논리 픽셀) 이상이면 왼쪽 고정 메뉴 + 목록의 2단, 미만이면 1단(서랍 메뉴). 600 에서 2단이 된다.
/// 1200 이상도 이번에는 같은 2단이다 (상세 패널은 4B, 계약 O8).
const double wideLayoutMinWidth = 600;

/// 왼쪽 고정 메뉴의 폭.
const double menuPanelWidth = 320;

/// 서랍 메뉴가 화면 폭에서 차지하는 비율 (`02-menu` 캡처: 1080 중 933).
const double menuDrawerWidthFraction = 0.864;

/// 서랍 메뉴의 최대 폭.
const double menuDrawerMaxWidth = 360;

/// 목록 본문의 최대 폭 (넓은 화면에서 줄이 끝없이 늘어나지 않게).
const double listBodyMaxWidth = 720;

/// 1단(서랍)에서 완료 안내 줄을 서랍 맨 아래 「추가」 줄(높이 56) 위로 올리는 높이. 안내 줄이 서랍·가림막 위에 뜨므로(Q100)
/// 서랍을 연 채에도 「추가」 단추를 덮지 않게 한다. 2단은 메뉴가 왼쪽에 고정이라 안내가 메뉴와 겹치지 않아 0 이다.
const double completeNoticeNarrowLift = 56;

/// 빠른 추가 대화상자(넓은 화면) 폭.
const double quickAddDialogWidth = 480;

/// 이 폭을 기준으로 2단인가.
bool isWideLayout(double width) => width >= wideLayoutMinWidth;

// ── 할 일 상세 (B-flutter §4.4, spec §2 S7, 4B-1 계약 단계 2). 화면 배치 값이다 (정책 값이 아니다, H-i 임시) ──

/// 이 폭 이상이면 상세가 목록 오른쪽 셋째 단 패널로 열린다 (열었을 때만, `detailPanelOnlyWhenOpen`). 600~1199 는 가운데 팝업, 600 미만은 아래 시트.
const double detailPanelMinWidth = 1200;

/// 오른쪽 상세 패널의 폭.
const double detailPanelWidth = 440;

/// 가운데 팝업의 폭과 화면 높이에서 차지하는 비율.
const double detailPopupWidth = 520;
const double detailPopupHeightFraction = 0.86;

/// 가운데 팝업의 바깥 여백.
const double detailPopupInset = 24;

/// 상세에 남은 높이가 이보다 낮으면(가로 휴대폰에서 자판이 뜬 팝업) 고치는 칸이 보이게 접는다: 태그 칸이 열려 있으면 머리 도구 막대를,
/// 아니면 입력 막대를 숨기고 팝업의 위아래 바깥 여백을 없앤다. 머리(약 56) + 입력 막대(약 53) + 글 칸이 들어갈 자리가 기준이다 (B-flutter §4.4).
const double detailCompactHeight = 200;

/// 아래 시트의 처음 높이(화면 높이의 비율, 캡처 `12-detail-text`: 시트 위 모서리가 높이의 58% 지점).
const double detailSheetHeightFraction = 0.42;

/// 시트 위 모서리 반경.
const double detailSheetTopRadius = 28;

/// 시트를 끄는 자리(맨 위 띠)의 높이. 이 띠는 버튼이 아니고 접근성 노드가 없다.
const double detailDragStripHeight = 24;

/// 이만큼(논리 픽셀) 끌거나 이 속도(논리 픽셀/초)로 쓸어 넘기면 시트가 전체 화면·시트·닫힘으로 바뀐다.
const double detailSheetDragThreshold = 48;
const double detailSheetFlingVelocity = 700;

/// 시트가 전체 화면으로 커지고 줄어드는 시간.
const Duration detailSheetAnimation = Duration(milliseconds: 220);

// ── 상세 위에 뜨는 팝업·창 (원본 캡처 `16`·`17`·`17b`·`18`·`19`, 2.625 배 화면이라 캡처 픽셀 ÷ 2.625) ──

/// ⋮·이동 아래 시트의 최대 폭 (넓은 화면에서는 가운데에 뜬다)·위 모서리 반경, 시트 안 흰 카드·우선순위 팝업·태그 후보의 모서리 반경.
const double popupSheetMaxWidth = 640;
const double popupSheetTopRadius = 20;
const double popupCardRadius = 14;

/// 이동 시트의 높이(화면 높이의 비율, 캡처 `18`: 위 모서리가 높이의 39% 지점).
const double popupMoveSheetHeightFraction = 0.62;

/// ⋮ 위 타일 줄의 칸 수와 타일 한 변 (캡처 `19`: 네 칸, 147px).
const int popupTilesPerRow = 4;
const double popupTileSize = 56;

/// 우선순위 팝업과 태그 후보 카드의 폭 (캡처 `16`·`17`: 515px).
const double priorityMenuWidth = 196;
const double tagCandidateCardWidth = 196;

/// 태그 후보 카드의 최대 높이 (넘으면 스크롤).
const double tagCandidateCardMaxHeight = 200;

/// 「태그 추가」 창의 최대 폭.
const double popupDialogMaxWidth = 400;

/// 이 폭을 기준으로 상세가 오른쪽 패널인가.
bool isDetailPanelLayout(double width) => width >= detailPanelMinWidth;

// ── 빠른 추가 도구 줄·「#」 후보 (4B-2 계약 단계 3, 4B-3 단계 1: 입력 시트 위에 겹쳐 뜬다, 캡처 `10b`) ──

/// 「#」 후보 카드의 최대 높이(넘으면 안에서 스크롤)와 후보가 없을 때(와 있을 때도) 칸과 도구 줄 사이의 간격.
/// 카드는 시트 밖 위에 겹쳐 뜨므로 카드가 나타나도 이 간격은 변하지 않는다.
const double quickAddCandidateMaxHeight = 132;
const double quickAddToolGap = 28;

/// 「#」 후보 카드: 카드 왼쪽이 시트(대화상자) 왼쪽에서 떨어진 거리(캡처 `10b`: 약 136px ÷ 2.625 ≈ 52dp), 폭(캡처 `10b` 515px ≈ 196dp, 태그 후보 카드 폭과 같은 값),
/// 줄 높이(캡처 105px ≈ 40dp), 카드 위·아래 안쪽 여백(첫 줄 위 약 10dp), 줄 글자 왼쪽 안쪽 여백(카드 왼쪽에서 약 20dp), 첫 줄 강조 알약의 가로 안쪽 여백과 반경(`[임시, Q133]`).
const double quickAddCandidateLeft = 52;
const double quickAddCandidateWidth = tagCandidateCardWidth;
const double quickAddCandidateRowHeight = 40;
const double quickAddCandidateVerticalPadding = 10;
const double quickAddCandidateTextInset = 20;
const double quickAddCandidateHighlightInset = 10;
const double quickAddCandidateHighlightRadius = 12;

/// 카드가 화면 위쪽(안전 영역)에서 띄우는 최소 간격(dp). 카드가 들어갈 자리가 [quickAddCandidateRowHeight] 보다 작으면 카드를 그리지 않는다 (`[임시, Q133]`).
const double quickAddCandidateSafeGap = 8;

/// 「#」 후보 카드의 바탕 (캡처 `10b`: 흰 바탕에 그림자) 과 첫 줄 강조 알약의 바탕(옅은 회색, 모양만).
const Color quickAddCandidateBackground = Color(0xFFFFFFFF);

/// 겹쳐 뜨는 「#」 후보 카드의 그림자 색 (4B-3 단계 1: 카드가 시트 위에 뜨므로 그림자로 떨어져 보인다).
const Color quickAddCandidateShadow = Color(0x33000000);
const Color quickAddCandidateHighlight = Color(0xFFF7F7F9);

/// 빠른 추가 뒤의 가림막. 캡처 `11-quickadd-title` 에서 바탕 (242,243,247) 이 (165,166,170) 으로 보여 검정 투명도 약 32% 다
/// (Flutter 기본 가림막은 54% 라 훨씬 어둡다, 4B-2 검수 1회차 필수 수정 6).
const Color quickAddScrimColor = Color(0x51000000);

/// 빠른 추가 보내기 단추는 캡처 `11` 에서 가로로 긴 알약이다 (약 105×78px ÷ 2.625 ≈ 40×30dp, 위치·색은 그대로).
const double quickAddSendButtonWidth = 40;
const double quickAddSendButtonHeight = 30;

// ── 부모 연결 화면 (4B-2 계약 단계 5, 원본 캡처 `22`: 화면 전체를 덮는 아래 시트) ──

/// 넓은 화면에서 부모 연결 시트의 높이(화면 높이의 비율, 좁은 화면은 전체), 후보 줄 왼쪽 목록 색 띠의 폭, 둥근 선택 표시의 지름, 후보 카드 모서리 반경 `[임시, Q84]`.
const double parentLinkSheetHeightFraction = 0.9;
const double parentCandidateStripWidth = 4;

/// 후보 줄 안쪽 여백과 글자 (4B-3 단계 2, 원본 캡처 `22` 을 ÷2.625 한 dp):
/// 줄 높이(줄 사이 간격) 약 65dp(165~176px), 둥근 선택 표시 지름 약 17.5dp(46px), 그 왼쪽 끝은 카드 왼쪽에서 약 15dp(색 띠 포함),
/// 제목 시작 x 약 57dp(150px, 시트 왼쪽 기준), 제목 → 목록 이름 세로 간격 약 22.9dp(60px), 제목 글자는 4B-2 보다 약 15% 작다.
/// 글줄 높이는 글꼴과 상관없이 고정한다(strut): 글꼴마다 다른 줄 높이 때문에 줄 높이가 흔들리지 않게 한다.
const double parentCandidateTopPadding = 22;
const double parentCandidateRightPadding = 20;
const double parentCandidateBottomPadding = 2.8;
const double parentSelectMarkSize = 17.5;
const double parentSelectMarkLeft = 11;
const double parentSelectMarkRight = 8.6;
const double parentSelectCheckSize = 12;
const double parentCandidateTitleFontSize = 14.5;
const double parentCandidateTitleLineHeight = 18;
const double parentCandidateSubFontSize = 14;
const double parentCandidateSubLineHeight = 16.8;
const double parentCandidateLineGap = 5.5;
const double parentCandidateCardRadius = 14;

// ── 상세 입력 막대 (원본 캡처 `14b`·`23`: 1080px 폭, 배율 2.625) ──

/// 태그·체크리스트·📎 그림의 가운데 x 가 캡처에서 80·196·312px 이다: 간격 116px, 첫 가운데 80px.
/// 누름 상자의 기본 크기는 플랫폼마다 다를 수 있어(안드로이드 48dp, 데스크톱 웹 40dp) 폭과 높이를 정해 둔다.
/// 폭 ≈ 44dp 는 원본의 간격을 따른 값이다. 그래야 그림 자리가 웹과 안드로이드에서 같고 첨부 카드를 한 값으로 붙일 수 있다 (A44 (5)).
const double detailBarButtonWidth = 116 / 2.625;
const double detailBarButtonHeight = 48;
const double detailBarLeftPadding = 80 / 2.625 - detailBarButtonWidth / 2;

// ── 첨부 (4B-3, 원본 캡처 `23`: 입력 막대 📎 위에 뜨는 카드. 캡처 픽셀 ÷ 배율 2.625 = dp) ──

/// `Icons.attach_file` 의 **보이는 그림**이 아이콘 상자(24 칸 격자) 안에서 차지하는 네모: 가로 7~18, 세로 1~23.
/// 카드 자리는 누름 상자가 아니라 이 네모에서 잰다(캡처에서 잰 방법과 같다).
const double attachGlyphLeftFraction = 7 / 24;
const double attachGlyphTopFraction = 1 / 24;
const double attachGlyphRightFraction = 18 / 24;
const double attachGlyphBottomFraction = 23 / 24;

/// 카드 폭: 캡처의 카드는 x 254px 에서 779px 까지다(읽기에 따라 523~525px). 523px ÷ 2.625 ≈ 199dp.
const double attachCardWidth = 523 / 2.625;
const double attachCardRowHeight = 40;

/// 카드 아래 끝 → 📎 그림 위 끝: 캡처에서 카드 아래 끝 2131px, 그림 위 끝 2178px 로 47px 이다. 검수 허용(50±21px)의 가운데 값
/// 50px ÷ 2.625 ≈ 19dp 를 쓴다.
const double attachCardGap = 50 / 2.625;

/// 📎 그림 가운데 → 카드 왼쪽: 캡처에서 그림 가운데 x 311.5px(290~333), 카드 왼쪽 254px 로 57.5px ÷ 2.625 ≈ 22dp.
const double attachCardLeftFromGlyphCenter = 57.5 / 2.625;

/// 팝업 메뉴 항목 위아래 여백(`showMenu` 의 PopupMenu 안쪽 여백). 카드 높이 = 줄 수 × 줄 높이 + 2 × 8.
const double attachCardVerticalPadding = 8;

/// ⋮ 「첨부」 창 (원본 캡처 `28`, 픽셀 ÷ 2.625): 화면 좌우 여백 57px, 제목 왼쪽 64px, 줄 간격 126px(48dp), 아이콘 가운데가 창 왼쪽에서
/// 95px, 글자가 148px, 「취소」 글자 오른쪽 끝이 창 오른쪽에서 71px. 최대 폭은 태그 창과 같은 [popupDialogMaxWidth].
const double attachDialogInset = 57 / 2.625;
const double attachDialogSidePadding = 24;
const double attachDialogTopPadding = 22;
// 제목 「첨부」의 글자 폭이 캡처의 78px(허용 ±5%)가 되는 크기다. 20 은 93px 였다.
const double attachDialogTitleFontSize = 17;
const double attachDialogTitleGap = 8;
const double attachDialogRowHeight = 126 / 2.625;
const double attachDialogIconGap = 8;
const double attachDialogTextFontSize = 16;
const double attachDialogActionGap = 8;
const double attachDialogActionRightPadding = 15;
const double attachDialogBottomPadding = 12;

/// 첨부 칸 한 줄: 아이콘 크기, 줄 안쪽 가로 여백, 위아래 여백, 파일 이름 글자 크기 `[임시, Q129]` (성공한 칸의 캡처가 없다).
const double attachRowIconSize = 24;
const double attachRowVerticalPadding = 10;
const double attachRowFontSize = 15;
const double attachRowSubFontSize = 13;
