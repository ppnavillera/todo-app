import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/core/rules/swipe/swipe_judge.dart';

// 캡처 `6-01b`·`6-02b` (1080px / 배율 2.625)에서 읽은 대략의 폭: 행 380, 오른쪽 밀기 묶음 176, 왼쪽 묶음 224.
const double _row = 380;
const double _rightPanel = 176;
const double _leftPanel = 224;

SwipeOutcome _right(double offset, {double velocity = 0}) => judgeRowSwipe(
  offset: offset,
  rowWidth: _row,
  panelWidth: _rightPanel,
  velocity: velocity,
);

SwipeOutcome _left(double distance, {double velocity = 0}) => judgeRowSwipe(
  offset: -distance,
  rowWidth: _row,
  panelWidth: _leftPanel,
  velocity: velocity,
);

Matcher _opens(SwipeSide side) =>
    isA<SwipeStaysOpen>().having((o) => o.side, 'side', side);

Matcher _runs(SwipeButton button) =>
    isA<SwipeRuns>().having((o) => o.button, 'button', button);

void main() {
  group('§5.11.6 F8 2 행 밀기 판정', () {
    test(
      '§5.11.6 6A A1 오른쪽은 「완료」·「상단 고정」, 왼쪽은 「이동」·「삭제」·「날짜」 (`6-01b`·`6-02b`), 포기 없음',
      () {
        expect((_right(120) as SwipeStaysOpen).buttons, [
          SwipeButton.complete,
          SwipeButton.pin,
        ]);
        expect((_left(150) as SwipeStaysOpen).buttons, [
          SwipeButton.move,
          SwipeButton.delete,
          SwipeButton.date,
        ]);
      },
    );

    test('§5.11.6 6A A1 짧게: 묶음 폭의 절반부터 단추가 남고 그보다 짧으면 닫힌다', () {
      expect(
        _right(_rightPanel * swipeOpenPanelFraction - 1),
        isA<SwipeClosed>(),
      );
      expect(
        _right(_rightPanel * swipeOpenPanelFraction),
        _opens(SwipeSide.right),
      );
      expect(
        _left(_leftPanel * swipeOpenPanelFraction - 1),
        isA<SwipeClosed>(),
      );
      expect(
        _left(_leftPanel * swipeOpenPanelFraction),
        _opens(SwipeSide.left),
      );
      expect(_right(0), isA<SwipeClosed>());
    });

    test('F8 2 6A A89 A91 왼쪽 끝까지 = 「날짜」, 오른쪽 끝까지 = 「완료」. 경계 1px', () {
      final full = fullSwipeDistance(rowWidth: _row, panelWidth: _leftPanel);
      expect(full, _row * swipeFullRatio);
      expect(_left(full - 1), _opens(SwipeSide.left));
      expect(_left(full), _runs(SwipeButton.date));
      expect(_right(full - 1), _opens(SwipeSide.right));
      expect(_right(full), _runs(SwipeButton.complete));
    });

    test('§5.11.7 6A A90 어떤 거리·속도에서도 「삭제」는 바로 실행되지 않는다', () {
      for (var d = 0.0; d <= _row; d += 1) {
        for (final v in [
          -5000.0,
          -swipeFlingVelocity,
          0.0,
          swipeFlingVelocity,
          5000.0,
        ]) {
          final outcome = _left(d, velocity: -v);
          if (outcome is SwipeRuns) {
            expect(outcome.button, SwipeButton.date);
          }
        }
      }
    });

    test('§5.11.6 튕김은 단추를 열기만 하고 바로 실행하지 않는다. 반대로 튕기면 닫는다', () {
      expect(_right(10, velocity: swipeFlingVelocity), _opens(SwipeSide.right));
      expect(_left(10, velocity: -swipeFlingVelocity), _opens(SwipeSide.left));
      expect(
        _left(10, velocity: -(swipeFlingVelocity - 1)),
        isA<SwipeClosed>(),
      );
      expect(_right(300, velocity: -swipeFlingVelocity), isA<SwipeClosed>());
      expect(_left(200, velocity: swipeFlingVelocity), isA<SwipeClosed>());
    });

    test('F8 2 좁은 행에서도 「끝까지」는 단추 묶음보다 멀고 행 폭 안이다', () {
      final narrow = fullSwipeDistance(rowWidth: 280, panelWidth: _leftPanel);
      expect(narrow, greaterThan(_leftPanel));
      expect(narrow, lessThanOrEqualTo(280 * swipeFullMaxRatio));
      final wide = fullSwipeDistance(rowWidth: 800, panelWidth: _leftPanel);
      expect(wide, 800 * swipeFullRatio);
    });

    test('§5.11.6 그쪽에 단추가 없으면(묶음 폭 0) 밀리지 않는다', () {
      expect(
        judgeRowSwipe(offset: 300, rowWidth: _row, panelWidth: 0),
        isA<SwipeClosed>(),
      );
      expect(
        judgeRowSwipe(offset: 300, rowWidth: 0, panelWidth: _rightPanel),
        isA<SwipeClosed>(),
      );
    });

    test('§5.11.6 6A A4 D15 화면 왼쪽 가장자리에서 시작한 끌기는 행 밀기가 아니다', () {
      expect(rowSwipeMayStart(0), isFalse);
      expect(rowSwipeMayStart(swipeDrawerEdgeWidth), isFalse);
      expect(rowSwipeMayStart(swipeDrawerEdgeWidth + 1), isTrue);
    });
  });

  group('§5.11.8 6B A135 휴지통 밀기', () {
    test('§5.11.8 짧게 밀고 놓아도 오른쪽 = 복원, 왼쪽 = 영구 삭제 확인', () {
      expect(
        judgeTrashSwipe(offset: trashSwipeMinDistance),
        TrashSwipe.restore,
      );
      expect(
        judgeTrashSwipe(offset: -trashSwipeMinDistance),
        TrashSwipe.askPurge,
      );
      expect(judgeTrashSwipe(offset: 380), TrashSwipe.restore);
      expect(judgeTrashSwipe(offset: -380), TrashSwipe.askPurge);
    });

    test('§5.11.8 최소 거리 아래의 흔들림은 튕겨도 아무 일 없고, 반대로 튕기면 취소', () {
      expect(
        judgeTrashSwipe(offset: trashSwipeMinDistance - 1, velocity: 5000),
        TrashSwipe.none,
      );
      expect(
        judgeTrashSwipe(offset: -(trashSwipeMinDistance - 1), velocity: -5000),
        TrashSwipe.none,
      );
      expect(
        judgeTrashSwipe(offset: 200, velocity: -swipeFlingVelocity),
        TrashSwipe.none,
      );
      expect(
        judgeTrashSwipe(offset: -200, velocity: swipeFlingVelocity),
        TrashSwipe.none,
      );
    });
  });
}
