/// 완료 직후 목록·메뉴 갱신 시간 (spec §5.11.6 [확인]).
///
/// 체크 상자를 누르면 그 행만 바로 완료 모양으로 다시 그리고, 이 시간이 지난 뒤에 목록과 메뉴를 갱신한다(행이 목록에서 빠지고 개수가 바뀐다).
/// [확인] 이라 `policies.dart` 가 아니라 이 모듈 안의 이름 있는 상수다 (4A-2 계약 8장 새 값 표). 되돌리기 안내를 닫는 시간은 다른 값이다 (`undoNoticeDuration`).
library;

/// 체크한 뒤 목록·메뉴를 갱신하기까지의 시간 (150ms).
const Duration completeRefreshDelay = Duration(milliseconds: 150);
