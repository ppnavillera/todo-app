/// 목록 행의 밀기·마우스 올림 단추·선택 모드 진입 (§5.11.6 F8 2, `6-01`·`6-01b`·`6-02b`·`61`, 6A 결A3·A4·A10·D15·D19).
///
/// 행의 모양은 [SwipeRow.child] 가 그리고, 여기는 그 위의 몸짓만 맡는다. 무엇을 저장하는지·빠른 지정과 이동 창을 여는 것은
/// [SwipeRow.onAction] 을 받는 쪽의 일이다. 거리 판정은 `core/rules/swipe`, 길게 누르기 판정은 `core/rules/selection`.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../app/app_theme.dart';
import '../../app/screen_strings.dart' as str;
import '../../core/rules/policies/policies.dart';
import '../../core/rules/selection/selection.dart';
import '../../core/rules/swipe/swipe_judge.dart';
import 'task_action_strings.dart' as ts;

/// 캡처에서 읽은 알약 색 (`6-01b`·`6-02b`).
const Color swipeCompleteColor = Color(0xFF0BCD9A);
const Color swipePinColor = Color(0xFFFFB000);
const Color swipeMoveColor = Color(0xFF4773FA);
const Color swipeDeleteColor = Color(0xFFE03131);
const Color swipeDateColor = Color(0xFFFF9314);

// `6-01b`·`6-02b` 에서 읽은 크기 (dp): 바깥 여백 8, 알약 사이 4, 높이 36.
const double _panelPadding = 8;
const double _pillGap = 4;
const double _pillHeight = 36;
const double _pillWidth = 67;
const double _pinPillWidth = 90;
const double _unpinPillWidth = 112;
const double _hoverButtonSize = 32;

/// 밀기를 듣는 입력. 마우스·트랙패드는 끌어도 밀지 않는다: PC 는 올림 단추를 쓴다 (spec-ext §15.5, 6A A1).
const Set<PointerDeviceKind> _swipeDevices = {
  PointerDeviceKind.touch,
  PointerDeviceKind.stylus,
  PointerDeviceKind.invertedStylus,
};

/// 한 번에 한 줄만 열려 있게 같은 목록의 [SwipeRow] 들이 나눠 갖는다.
class SwipeRowGroup extends ValueNotifier<Object?> {
  SwipeRowGroup() : super(null);
}

extension on SwipeSide {
  double get sign => this == SwipeSide.right ? 1 : -1;
}

/// 방금 누른 마우스 올림 단추. 누른 줄이 빠지면 아래 줄의 같은 단추가 그 자리로 올라오므로, 그 단추가 두 번째 누름을
/// 받지 않게 한다 (§5.11.7). 줄은 사라질 수 있어 줄 밖에 둔다.
abstract final class _HoverRepress {
  static String? _taskId;
  static Offset _at = Offset.zero;
  static Timer? _timer;

  /// 떠 있는 [SwipeRow] 의 수. 하나도 없으면 잊는다.
  static int rows = 0;

  /// 이 누름을 받으면 true. 받지 않은 누름도 시간을 다시 잰다 (여러 번 잇달아 누르는 경우).
  static bool accept(String taskId, Offset at) {
    final repeat =
        _timer != null &&
        taskId != _taskId &&
        (at - _at).distance <= swipeHoverRepressSlop;
    if (!repeat) {
      _taskId = taskId;
      _at = at;
    }
    _timer?.cancel();
    _timer = Timer(swipeHoverRepressGuard, forget);
    return !repeat;
  }

  static void forget() {
    _timer?.cancel();
    _timer = null;
    _taskId = null;
  }
}

class SwipeRow extends StatefulWidget {
  const SwipeRow({
    super.key,
    required this.taskId,
    required this.title,
    this.child,
    this.builder,
    required this.onAction,
    this.canComplete = true,
    this.hidesOnComplete = true,
    this.pinned = false,
    this.enabled = true,
    this.group,
    this.onVibrate,
    this.onEnterSelection,
    this.longPressEnters = true,
  }) : assert((child == null) != (builder == null));

  /// 이 줄의 할 일. 바뀌면 열린 단추·숨김·날짜 알약을 모두 닫고, 누르고 있던 몸짓도 버린다 (key 없이 써서 다른 줄의
  /// 상태를 물려받지 않게).
  final String taskId;

  /// 접근성 이름에 넣는 제목 (비면 「제목 없음」).
  final String title;
  final Widget? child;

  /// [child] 대신: 마우스 올림 단추를 받아 줄 안에 **겹쳐** 놓는다 (줄의 자리를 바꾸지 않는다). 올리지 않았으면 null.
  /// `actions` 는 화면 읽기의 동작 「완료」·「삭제」·「이동」이다 (단추를 누른 것과 같은 길). 줄의 접근성 노드에 단다.
  final Widget Function(
    BuildContext context,
    Widget? hover,
    Map<CustomSemanticsAction, VoidCallback> actions,
  )?
  builder;

  /// false 면 「완료」 단추가 없고 끝까지 밀어도 완료하지 않는다 (노트, 열려 있지 않은 할 일).
  final bool canComplete;

  /// false 면 「완료」를 눌러도 줄을 숨기지 않는다 (완료하지 않고 안내만 하는 반복 할 일).
  final bool hidesOnComplete;

  /// 단추를 눌렀거나 끝까지 밀었다. 「날짜」는 돌려준 Future 가 끝날 때까지 (끝까지 민 때) 알약이 줄을 덮은 채로 있다.
  /// 「완료」는 부른 뒤 줄을 420ms 숨긴다. 받는 쪽도 목록을 그동안 다시 그리지 않아야 한다.
  final FutureOr<void> Function(SwipeButton button) onAction;

  final bool pinned;

  /// false 면 밀기·마우스 올림 단추가 없다 (체크리스트 항목 줄 등).
  final bool enabled;
  final SwipeRowGroup? group;

  /// §5.11.7: 밀기 「삭제」에서 삭제 대기보다 **먼저** 부른다 (ITEM-204).
  final VoidCallback? onVibrate;

  /// 길게 눌렀다 떼기·PC 오른쪽 클릭 (ITEM-193). null 이면 듣지 않는다.
  final VoidCallback? onEnterSelection;

  /// false 면 [onEnterSelection] 을 오른쪽 클릭으로만 부른다: 길게 눌러 끄는 목록은 끌기 쪽이 뗀 것을 판정한다 (결A10).
  final bool longPressEnters;

  @override
  State<SwipeRow> createState() => _SwipeRowState();
}

class _SwipeRowState extends State<SwipeRow> {
  double _offset = 0;
  double _width = 0;
  bool _dragging = false;

  /// 손가락이 닿은 화면 가로 위치. 끌기 시작 위치는 이미 여유만큼 움직인 뒤라 쓰지 않는다.
  double _downX = 0;
  bool _hovered = false;
  bool _hidden = false;

  /// 끝까지 밀어 「날짜」가 열려 있는 동안.
  bool _asking = false;

  /// 앞에 부른 [SwipeRow.onAction] 이 아직 끝나지 않았다. 그동안은 다시 부르지 않는다.
  bool _busy = false;

  /// [SwipeRow.taskId] 가 바뀐 횟수. 앞 할 일의 동작이 늦게 끝나 새 줄의 상태를 건드리지 않게 한다.
  int _turn = 0;
  Timer? _redraw;
  double _pressMoved = 0;

  /// 마우스 올림 단추에 손가락·마우스가 닿은 자리. 키보드·보조 기술로 누르면 null.
  Offset? _buttonDownAt;

  /// 닿은 순간의 [_HoverRepress.accept]. 누르기와 떼기 사이에 줄이 바뀌어 누름이 버려져도 다음 누름을 막는다.
  bool _buttonAccepted = true;

  String get _title => widget.title.isEmpty ? str.emptyTitleText : widget.title;

  @override
  void initState() {
    super.initState();
    _HoverRepress.rows++;
    widget.group?.addListener(_onGroup);
  }

  @override
  void didUpdateWidget(SwipeRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.group, widget.group)) {
      oldWidget.group?.removeListener(_onGroup);
      widget.group?.addListener(_onGroup);
    }
    if (oldWidget.taskId != widget.taskId) {
      _turn++;
      _offset = 0;
      _dragging = false;
      _hidden = false;
      _asking = false;
      _busy = false;
      _redraw?.cancel();
      // 아래 것들을 새로 만들므로 나감 알림이 오지 않는다. 마우스가 아직 위에 있으면 다음 프레임에 다시 들어온다.
      _hovered = false;
      _buttonDownAt = null;
    }
    if (!widget.enabled) {
      _offset = 0;
      _dragging = false;
    }
  }

  @override
  void dispose() {
    widget.group?.removeListener(_onGroup);
    _redraw?.cancel();
    if (--_HoverRepress.rows == 0) {
      _HoverRepress.forget();
    }
    super.dispose();
  }

  void _onGroup() {
    if (!identical(widget.group!.value, this) && _offset != 0 && !_dragging) {
      setState(() => _offset = 0);
    }
  }

  void _close() => setState(() {
    _offset = 0;
    _dragging = false;
  });

  List<SwipeButton> _buttons(SwipeSide side) => [
    for (final button
        in side == SwipeSide.right ? rightSwipeButtons : leftSwipeButtons)
      if (widget.canComplete || button != SwipeButton.complete) button,
  ];

  double _widthOf(SwipeButton button) => switch (button) {
    SwipeButton.pin => widget.pinned ? _unpinPillWidth : _pinPillWidth,
    _ => _pillWidth,
  };

  double _panelWidth(SwipeSide side) {
    final buttons = _buttons(side);
    return buttons.fold(0.0, (sum, b) => sum + _widthOf(b)) +
        _pillGap * (buttons.length - 1) +
        _panelPadding * 2;
  }

  /// 끝까지 밀었을 때 실행되는 단추. 없으면 null.
  SwipeButton? _runsAt(double offset) {
    if (offset == 0 || _width <= 0) {
      return null;
    }
    final side = offset > 0 ? SwipeSide.right : SwipeSide.left;
    final outcome = judgeRowSwipe(
      offset: offset,
      rowWidth: _width,
      panelWidth: _panelWidth(side),
    );
    return outcome is SwipeRuns && _buttons(side).contains(outcome.button)
        ? outcome.button
        : null;
  }

  void _cancel() {
    // 누르기만 해도 끌기 인식이 취소되므로, 끌던 중일 때만 되돌린다.
    if (_dragging) {
      _close();
    }
  }

  void _start(DragStartDetails details) {
    // 화면 왼쪽 가장자리의 끌기는 서랍·뒤로가기의 것 (6A D15).
    _dragging = !_asking && rowSwipeMayStart(_downX);
    if (_dragging) {
      widget.group?.value = this;
    }
  }

  void _update(DragUpdateDetails details) {
    if (_dragging) {
      setState(
        () => _offset = (_offset + details.delta.dx).clamp(-_width, _width),
      );
    }
  }

  void _end(DragEndDetails details) {
    if (!_dragging) {
      return;
    }
    _dragging = false;
    final side = _offset > 0 ? SwipeSide.right : SwipeSide.left;
    final outcome = judgeRowSwipe(
      offset: _offset,
      rowWidth: _width,
      panelWidth: _panelWidth(side),
      velocity: details.velocity.pixelsPerSecond.dx,
    );
    switch (outcome) {
      case SwipeClosed():
        _close();
      case SwipeStaysOpen(side: final open):
        setState(
          () => _offset = open.sign * _panelWidth(open),
        );
      case SwipeRuns(:final button):
        if (_buttons(side).contains(button)) {
          _run(button, full: true);
        } else {
          setState(() => _offset = side.sign * _panelWidth(side));
        }
    }
  }

  Future<void> _run(SwipeButton button, {bool full = false}) async {
    if (_asking || _hidden || _busy) {
      // 끝까지 밀었는데 받지 않으면 줄이 밀린 채 남는다.
      if (full) {
        _close();
      }
      return;
    }
    _busy = true;
    final turn = _turn;
    try {
      await _act(button, full: full);
    } finally {
      if (turn == _turn) {
        _busy = false;
      }
    }
  }

  Future<void> _act(SwipeButton button, {required bool full}) async {
    if (button == SwipeButton.date && full) {
      setState(() {
        _asking = true;
        _offset = 0;
      });
      final turn = _turn;
      try {
        await widget.onAction(button);
      } finally {
        if (mounted && turn == _turn) {
          setState(() => _asking = false);
        }
      }
      return;
    }
    final hides = button == SwipeButton.complete && widget.hidesOnComplete;
    setState(() {
      _offset = 0;
      _hidden = hides;
    });
    if (hides) {
      _redraw = Timer(swipeRedrawDelay, () {
        if (mounted) {
          setState(() => _hidden = false);
        }
      });
    }
    await widget.onAction(button);
  }

  void _pressPill(SwipeButton button) {
    if (_busy) {
      return;
    }
    if (button == SwipeButton.delete) {
      widget.onVibrate?.call();
    }
    _run(button);
  }

  Map<CustomSemanticsAction, VoidCallback> _semanticsActions() => {
    if (widget.enabled)
      for (final (button, label) in [
        (SwipeButton.complete, ts.swipeComplete),
        (SwipeButton.delete, ts.swipeDelete),
        (SwipeButton.move, ts.swipeMove),
      ])
        if (button != SwipeButton.complete || widget.canComplete)
          CustomSemanticsAction(label: label): () => _run(button),
  };

  ({String text, String label, IconData icon, Color color}) _look(
    SwipeButton button,
  ) => switch (button) {
    SwipeButton.complete => (
      text: ts.swipeComplete,
      label: ts.a11ySwipeComplete(_title),
      icon: Icons.check,
      color: swipeCompleteColor,
    ),
    SwipeButton.pin => (
      text: widget.pinned ? ts.swipeUnpin : ts.swipePin,
      label: widget.pinned
          ? ts.a11ySwipeUnpin(_title)
          : ts.a11ySwipePin(_title),
      icon: Icons.vertical_align_top,
      color: swipePinColor,
    ),
    SwipeButton.move => (
      text: ts.swipeMove,
      label: ts.a11ySwipeMove(_title),
      icon: Icons.drive_file_move_outlined,
      color: swipeMoveColor,
    ),
    SwipeButton.delete => (
      text: ts.swipeDelete,
      label: ts.a11ySwipeDelete(_title),
      icon: Icons.delete_outline,
      color: swipeDeleteColor,
    ),
    SwipeButton.date => (
      text: ts.swipeDate,
      label: ts.a11ySwipeDate(_title),
      icon: Icons.calendar_month_outlined,
      color: swipeDateColor,
    ),
  };

  Widget _pill(
    SwipeButton button, {
    required double width,
    bool iconOnly = false,
  }) {
    final look = _look(button);
    void press() => _pressPill(button);
    return Semantics(
      container: true,
      button: true,
      label: look.label,
      onTap: _asking ? null : press,
      excludeSemantics: true,
      child: Material(
        key: ValueKey('swipe-pill:${button.name}'),
        color: look.color,
        borderRadius: BorderRadius.circular(_pillHeight / 2),
        child: InkWell(
          borderRadius: BorderRadius.circular(_pillHeight / 2),
          onTap: _asking ? null : press,
          child: SizedBox(
            width: width,
            height: _pillHeight,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(look.icon, size: 18, color: Colors.white),
                    if (!iconOnly) ...[
                      const SizedBox(width: 6),
                      Text(
                        look.text,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 드러난 자리: 화면 바탕색 띠에 알약. 바깥 가장자리에 붙고, 끝까지 밀면 실행될 알약 하나가 띠를 채운다.
  Widget _panel(double offset) {
    final right = offset > 0;
    final side = right ? SwipeSide.right : SwipeSide.left;
    final revealed = offset.abs();
    final runs = _asking ? SwipeButton.date : _runsAt(offset);
    final Widget content;
    if (runs != null) {
      content = Center(
        child: _pill(
          runs,
          width: math.max(0, revealed - _panelPadding * 2),
          iconOnly: _asking,
        ),
      );
    } else {
      final width = _panelWidth(side);
      final buttons = _buttons(side);
      content = OverflowBox(
        alignment: right ? Alignment.centerLeft : Alignment.centerRight,
        minWidth: width,
        maxWidth: width,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: _panelPadding),
          child: Row(
            children: [
              for (var i = 0; i < buttons.length; i++) ...[
                if (i > 0) const SizedBox(width: _pillGap),
                _pill(buttons[i], width: _widthOf(buttons[i])),
              ],
            ],
          ),
        ),
      );
    }
    return Positioned(
      top: 0,
      bottom: 0,
      left: right ? 0 : null,
      right: right ? null : 0,
      width: revealed,
      child: ClipRect(
        child: ColoredBox(color: appPageBackground, child: content),
      ),
    );
  }

  Widget _hoverButton(SwipeButton button) {
    final look = _look(button);
    // 마우스 단추는 진동 없이 같은 일을 한다.
    void press() {
      final at = _buttonDownAt;
      _buttonDownAt = null;
      if (at == null || _buttonAccepted) {
        _run(button);
      }
    }

    return Semantics(
      container: true,
      button: true,
      label: look.label,
      onTap: press,
      excludeSemantics: true,
      child: Listener(
        onPointerDown: (event) {
          if (event.buttons == kPrimaryButton) {
            _buttonDownAt = event.position;
            _buttonAccepted = _HoverRepress.accept(
              widget.taskId,
              event.position,
            );
          }
        },
        child: IconButton(
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(
            width: _hoverButtonSize,
            height: _hoverButtonSize,
          ),
          style: IconButton.styleFrom(
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          icon: Icon(look.icon, size: 20, color: look.color),
          onPressed: press,
        ),
      ),
    );
  }

  Widget _content(BuildContext context) {
    final hover = _hovered && widget.enabled && _offset == 0;
    final buttons = [
      if (hover)
        for (final side in SwipeSide.values)
          for (final button in _buttons(side)) _hoverButton(button),
    ];
    final builder = widget.builder;
    if (builder != null) {
      return builder(
        context,
        buttons.isEmpty
            ? null
            : ColoredBox(
                color: Colors.white,
                child: Row(mainAxisSize: MainAxisSize.min, children: buttons),
              ),
        _semanticsActions(),
      );
    }
    return Row(
      children: [
        Expanded(child: widget.child!),
        ...buttons,
      ],
    );
  }

  Widget _selectable(Widget child) {
    final enter = widget.onEnterSelection;
    if (enter == null) {
      return child;
    }
    final secondary = GestureDetector(
      // 오른쪽 클릭은 접근성 동작을 만들지 않는다.
      excludeFromSemantics: true,
      onSecondaryTap: enter,
      child: child,
    );
    if (!widget.longPressEnters) {
      return secondary;
    }
    return RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: {
        LongPressGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
              LongPressGestureRecognizer.new,
              (recognizer) => recognizer
                ..onLongPressStart = (_) {
                  _pressMoved = 0;
                }
                ..onLongPressMoveUpdate = (details) {
                  _pressMoved = math.max(
                    _pressMoved,
                    details.offsetFromOrigin.distance,
                  );
                }
                ..onLongPressEnd = (_) {
                  if (judgeLongPress(_pressMoved) == LongPressRelease.select) {
                    enter();
                  }
                },
            ),
      },
      child: secondary,
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      _width = constraints.maxWidth;
      final offset = _asking ? 0.0 : _offset;
      final Widget body = Stack(
        children: [
          Visibility(
            visible: !_asking,
            maintainSize: true,
            maintainAnimation: true,
            maintainState: true,
            child: Transform.translate(
              offset: Offset(offset, 0),
              child: Stack(
                children: [
                  _content(context),
                  // 열려 있는 줄을 누르면 닫기만 한다.
                  if (offset != 0 && !_dragging)
                    Positioned.fill(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        excludeFromSemantics: true,
                        onTap: _close,
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (_asking) _panel(-_width) else if (offset != 0) _panel(offset),
        ],
      );
      // 할 일이 바뀌면 몸짓 인식기까지 새로 만든다. 누른 채 바뀐 뒤 떼어도 새 할 일에 닿지 않는다 (§5.11.7).
      return KeyedSubtree(
        key: ValueKey(widget.taskId),
        child: TapRegion(
          // 열어 둔 줄은 밖을 누르면 닫는다.
          onTapOutside: (_) {
            if (_offset != 0 && !_dragging) {
              _close();
            }
          },
          child: Visibility(
          visible: !_hidden,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          child: MouseRegion(
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              supportedDevices: _swipeDevices,
              // 접근성 동작(좌우 스크롤)은 만들지 않는다: 한 번 보내면 끝까지 민 것과 같아 완료나 날짜 창이 된다.
              excludeFromSemantics: true,
              onHorizontalDragDown: widget.enabled
                  ? (details) => _downX = details.globalPosition.dx
                  : null,
              onHorizontalDragStart: widget.enabled ? _start : null,
              onHorizontalDragUpdate: widget.enabled ? _update : null,
              onHorizontalDragEnd: widget.enabled ? _end : null,
              onHorizontalDragCancel: widget.enabled ? _cancel : null,
              child: ClipRect(child: _selectable(body)),
            ),
          ),
        ),
        ),
      );
    },
  );
}
