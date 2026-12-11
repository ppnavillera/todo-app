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
