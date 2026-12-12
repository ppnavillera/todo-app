/// 반응형 틀의 폭 기준과 크기 (B-flutter §4.4, 계약 단계 3). 이름 있는 상수로만 쓴다.
library;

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

/// 이 폭을 기준으로 상세가 오른쪽 패널인가.
bool isDetailPanelLayout(double width) => width >= detailPanelMinWidth;
