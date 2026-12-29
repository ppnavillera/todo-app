/// 행 밀기의 거리 판정 — spec.md F8 2·§5.11.6·§5.11.7·§5.11.8 / 6A 계약 결A3·A4·D15·D19, 6B D19. 순수 Dart.
///
/// 거리·속도는 논리 픽셀이고 **오른쪽으로 민 것이 양수**다. 「오른쪽 밀기」는 손가락이 오른쪽으로 간 것이다.
library;

import '../policies/policies.dart';

enum SwipeButton { complete, pin, move, delete, date }

/// §5.11.6 2단계·F8 2 [확인]: 밀어서 완료하면 바로 처리하고, 그 항목을 잠시 숨겼다가 이 시간 뒤 다시 그린다.
const Duration swipeRedrawDelay = Duration(milliseconds: 420);

/// §5.11.6 [확인: 원본 화면] `6-01b`: 오른쪽으로 밀면 「완료」·「상단 고정」.
const List<SwipeButton> rightSwipeButtons = [
  SwipeButton.complete,
  SwipeButton.pin,
];

/// §5.11.6 [확인: 원본 화면] `6-02b`: 왼쪽으로 밀면 「이동」·「삭제」·「날짜」. 기본 밀기에는 포기가 없다 (결A3).
const List<SwipeButton> leftSwipeButtons = [
  SwipeButton.move,
  SwipeButton.delete,
  SwipeButton.date,
];

enum SwipeSide {
  /// 오른쪽으로 밀어 왼쪽에 단추가 드러남.
  right,

  /// 왼쪽으로 밀어 오른쪽에 단추가 드러남.
  left,
}

/// 손을 뗐을 때의 결과.
sealed class SwipeOutcome {
  const SwipeOutcome();
}

/// 행이 제자리로.
final class SwipeClosed extends SwipeOutcome {
  const SwipeClosed();
}

/// 단추가 남는다. 눌러야 실행한다.
final class SwipeStaysOpen extends SwipeOutcome {
  const SwipeStaysOpen(this.side);

  final SwipeSide side;

  List<SwipeButton> get buttons =>
      side == SwipeSide.right ? rightSwipeButtons : leftSwipeButtons;
}

/// 끝까지 밀어 바로 실행한다. 「삭제」는 어떤 거리·속도에서도 여기에 오지 않는다 (6A D19, A90).
final class SwipeRuns extends SwipeOutcome {
  const SwipeRuns(this.button);

  final SwipeButton button;
}

/// 「끝까지」가 되는 거리. 단추 묶음([panelWidth])보다 [swipeFullBeyondPanel] 은 더 가야 하고, 행 폭의 [swipeFullMaxRatio] 를 넘지 않는다.
double fullSwipeDistance({
  required double rowWidth,
  required double panelWidth,
}) {
  final byRatio = rowWidth * swipeFullRatio;
  final byPanel = panelWidth + swipeFullBeyondPanel;
  final wanted = byRatio > byPanel ? byRatio : byPanel;
  final most = rowWidth * swipeFullMaxRatio;
  return wanted < most ? wanted : most;
}

/// 일반 목록 행을 놓았을 때. [offset] 은 지금 행이 밀려 있는 거리(열려 있던 것을 다시 끌었으면 합친 값),
/// [panelWidth] 는 **민 쪽** 단추 묶음의 폭(0 이면 그쪽 밀기가 없다), [velocity] 는 놓는 순간의 가로 속도(px/s).
///
/// 튕김은 단추를 열거나 닫기만 하고 **바로 실행하지 않는다** (바로 실행은 거리로만).
SwipeOutcome judgeRowSwipe({
  required double offset,
  required double rowWidth,
  required double panelWidth,
  double velocity = 0,
}) {
  if (offset == 0 || rowWidth <= 0 || panelWidth <= 0) {
    return const SwipeClosed();
  }
  final side = offset > 0 ? SwipeSide.right : SwipeSide.left;
  final fling = velocity.abs() >= swipeFlingVelocity;
  if (fling && velocity.sign != offset.sign) {
    return const SwipeClosed();
  }
  final distance = offset.abs();
  if (distance >=
      fullSwipeDistance(rowWidth: rowWidth, panelWidth: panelWidth)) {
    if (side == SwipeSide.left) {
      return const SwipeRuns(SwipeButton.date);
    }
    if (fullRightSwipeCompletes) {
      return const SwipeRuns(SwipeButton.complete);
    }
    return SwipeStaysOpen(side);
  }
  if (fling || distance >= panelWidth * swipeOpenPanelFraction) {
    return SwipeStaysOpen(side);
  }
  return const SwipeClosed();
}

enum TrashSwipe {
  none,

  /// 오른쪽: 바로 복원 [추정].
  restore,

  /// 왼쪽: 영구 삭제 확인 창 (`6-12`).
  askPurge,
}

/// 휴지통 행 (6B D19): 단추가 남지 않고, 최소 거리를 넘겨 놓으면 바로 그 동작이다. 반대로 튕기면 취소.
TrashSwipe judgeTrashSwipe({required double offset, double velocity = 0}) {
  if (offset.abs() < trashSwipeMinDistance) {
    return TrashSwipe.none;
  }
  if (velocity.abs() >= swipeFlingVelocity && velocity.sign != offset.sign) {
    return TrashSwipe.none;
  }
  return offset > 0 ? TrashSwipe.restore : TrashSwipe.askPurge;
}

/// 6A D15: 화면 왼쪽 가장자리에서 시작한 끌기는 서랍·뒤로가기의 것이다. [startX] 는 **화면** 기준 가로 위치.
bool rowSwipeMayStart(double startX) => startX > swipeDrawerEdgeWidth;
