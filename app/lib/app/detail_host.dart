import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../features/task_detail/detail_frame.dart';
import '../features/task_detail/task_detail_view.dart';
import 'app_theme.dart';
import 'layout.dart';
import 'sync_session.dart';

/// 폭 600 미만: 아래 시트로 상세를 연다 (spec §2 S7, B-flutter §4.4, 4B-1 계약 단계 2). 위로 끌면 전체 화면, 전체 화면에서 아래로 끌면 시트,
/// 시트에서 아래로 끌면 닫힌다. 가림막·Esc·안드로이드 뒤로가기로도 닫힌다.
///
/// 시트와 전체 화면은 **같은 위젯**이다 (높이만 애니메이션으로 바뀐다): 새 경로를 열지 않으므로 입력 칸·글이 그대로 이어진다.
Future<void> showTaskDetailSheet(
  BuildContext context, {
  required SyncSession session,
  required String taskId,
  bool openedFromAllView = false,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    enableDrag: false, // 끌기는 이 틀의 띠가 받는다 (기본 끌기와 경쟁하지 않게)
    backgroundColor: Colors.transparent,
    barrierColor: detailScrimColor,
    builder: (_) => _DetailSheetFrame(
      session: session,
      taskId: taskId,
      openedFromAllView: openedFromAllView,
    ),
  );
}

/// 폭 600~1199: 가운데 팝업으로 상세를 연다 (바깥을 누르거나 Esc·뒤로가기·← 로 닫는다).
/// 가로 휴대폰처럼 자판이 뜨면 높이가 모자란 화면에서는 위아래 바깥 여백을 접고 상세를 낮은 모양(`compact`)으로 바꾼다
/// (B-flutter §4.4, [detailCompactHeight]). 위젯 구조는 그대로 두고 값만 바꾼다(바뀌면 치던 칸이 포커스를 잃어 자판이 닫힌다).
Future<void> showTaskDetailPopup(
  BuildContext context, {
  required SyncSession session,
  required String taskId,
  bool openedFromAllView = false,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: detailScrimColor,
    builder: (dialogContext) {
      final size = MediaQuery.sizeOf(dialogContext);
      final keyboard = MediaQuery.viewInsetsOf(dialogContext).bottom;
      final short =
          keyboard > 0 &&
          size.height - keyboard - 2 * detailPopupInset < detailCompactHeight;
      return Dialog(
        insetPadding: EdgeInsets.symmetric(
          horizontal: detailPopupInset,
          vertical: short ? 0 : detailPopupInset,
        ),
        backgroundColor: Colors.white,
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: detailPopupWidth,
          height: size.height * detailPopupHeightFraction,
          child: LayoutBuilder(
            builder: (_, constraints) => TaskDetailView(
              session: session,
              taskId: taskId,
              frame: DetailFrame.popup,
              openedFromAllView: openedFromAllView,
              onClose: () => Navigator.of(dialogContext).pop(),
              compact: constraints.maxHeight < detailCompactHeight,
            ),
          ),
        ),
      );
    },
  );
}

class _DetailSheetFrame extends StatefulWidget {
  const _DetailSheetFrame({
    required this.session,
    required this.taskId,
    required this.openedFromAllView,
  });

  final SyncSession session;
  final String taskId;
  final bool openedFromAllView;

  @override
  State<_DetailSheetFrame> createState() => _DetailSheetFrameState();
}

class _DetailSheetFrameState extends State<_DetailSheetFrame> {
  bool _expanded = false;
  double _drag = 0;

  /// 전체 화면은 목록을 다 덮는다: 그동안은 목록 화면을 떠난 것이다 (결A15).
  void _setExpanded(bool expanded) {
    setState(() => _expanded = expanded);
    final actions = widget.session.actions;
    expanded ? actions.listLeft() : actions.listShown();
  }

  @override
  void dispose() {
    if (_expanded) {
      widget.session.actions.listShown();
    }
    super.dispose();
  }

  void _onDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    final up =
        _drag <= -detailSheetDragThreshold ||
        velocity <= -detailSheetFlingVelocity;
    final down =
        _drag >= detailSheetDragThreshold ||
        velocity >= detailSheetFlingVelocity;
    if (up) {
      if (!_expanded) {
        _setExpanded(true);
      }
    } else if (down) {
      if (_expanded) {
        _setExpanded(false);
      } else {
        Navigator.of(context).pop();
      }
    }
    _drag = 0;
  }

  /// 시트 맨 위의 끌기 띠. 버튼이 아니고 접근성 노드가 없다 (끌기 말고는 하는 일이 없다).
  Widget get _strip => GestureDetector(
    key: const Key('detail-drag-strip'),
    behavior: HitTestBehavior.opaque,
    onVerticalDragStart: (_) => _drag = 0,
    onVerticalDragUpdate: (d) => _drag += d.delta.dy,
    onVerticalDragEnd: _onDragEnd,
    child: const SizedBox(
      height: detailDragStripHeight,
      width: double.infinity,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    // 아래 시트 경로는 윗 안전 영역을 지워서(`media.padding.top` 이 0) 창에서 직접 읽는다. 안 그러면 전체 화면의 끌기 띠가
    // 상태 표시줄 밑에 깔려 거기서 끌면 기기 알림 창이 내려온다 (A9b).
    final statusBar = MediaQueryData.fromView(View.of(context)).padding.top;
    final height = _expanded
        ? media.size.height
        : media.size.height * detailSheetHeightFraction;
    // 시트 높이만큼만 차지한다 (화면 전체를 덮는 위젯이 있으면 그 위의 눌림이 가림막에 닿지 않아 가림막 누르기로 닫을 수 없다).
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: AnimatedContainer(
        duration: detailSheetAnimation,
        height: height,
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(_expanded ? 0 : detailSheetTopRadius),
          ),
        ),
        // 아래 안전 영역(안드로이드 내비게이션 바): 시트는 창 아래 끝까지 붙으므로 입력 막대가 바 밑으로 들어가지 않게 안쪽에서 비운다
        // (흰 바탕은 바 밑까지 남는다). 자판이 뜨면 `padding.bottom` 은 0 이라 위의 `viewInsets` 와 두 번 더해지지 않는다 (A38 (1)).
        child: Padding(
          padding: EdgeInsets.only(
            top: _expanded ? statusBar : 0,
            bottom: media.padding.bottom,
          ),
          child: TaskDetailView(
            session: widget.session,
            taskId: widget.taskId,
            frame: _expanded ? DetailFrame.fullScreen : DetailFrame.sheet,
            openedFromAllView: widget.openedFromAllView,
            onClose: () => Navigator.of(context).pop(),
            handle: _strip,
          ),
        ),
      ),
    );
  }
}

/// 폭 1200 이상: 목록 오른쪽 셋째 단 패널 (열었을 때만, D-62). 패널 틀만 그리고 내용은 상세 화면이다.
/// [taskId] 가 바뀌면 상세가 바뀌기 전에 이전 할 일의 예약된 저장을 먼저 실행한다 (C9).
class DetailPanel extends StatefulWidget {
  const DetailPanel({
    super.key,
    required this.session,
    required this.taskId,
    required this.onClose,
    this.openedFromAllView = false,
  });

  final SyncSession session;
  final String taskId;
  final VoidCallback onClose;

  /// 패널을 「전체」 보기에서 열었는가 (한도 검사가 무료도 Pro 한도로 본다, §5.3 1).
  final bool openedFromAllView;

  @override
  State<DetailPanel> createState() => _DetailPanelState();
}

class _DetailPanelState extends State<DetailPanel> {
  ModalRoute<Object?>? _route;

  /// Esc 를 상세에 넘기기 위한 열쇠 (태그 입력 칸이 떠 있으면 칸만 닫는다, B §4.4).
  final _viewKey = GlobalKey<TaskDetailViewState>();

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  /// Esc 로 닫기 (계약 A8). 패널은 경로가 아니라 목록 옆의 한 단이라 행을 눌러 연 직후에는 포커스가 패널 밖(목록 쪽)에 있다.
  /// 포커스를 옮기면 목록의 새 할 일 단축키·빠른 추가 칸이 영향을 받으므로, 패널이 있는 동안 키를 직접 듣는다.
  /// 위에 다른 창(메뉴·이동 창·대화상자)이 떠 있으면 이 경로가 맨 위가 아니므로 아무것도 하지 않고 그 창이 닫히게 둔다.
  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape ||
        _route?.isCurrent != true) {
      return false;
    }
    final view = _viewKey.currentState;
    if (view == null) {
      widget.onClose();
    } else {
      view.handleEscape();
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return SizedBox(
      width: detailPanelWidth,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(left: BorderSide(color: Color(0xFFE3E4E8))),
        ),
        // 패널 위에는 아래 여백을 대신 비워 주는 Scaffold 가 없다: 내비게이션 바와 자판을 여기서 비운다(흰 바탕은 그 밑까지 남는다).
        // 자판이 뜨면 `padding.bottom` 은 0 이라 두 번 더해지지 않는다 (시트의 A38 (1) 과 같다).
        child: Padding(
          padding: EdgeInsets.only(
            right: media.padding.right,
            bottom: media.viewInsets.bottom + media.padding.bottom,
          ),
          child: TaskDetailView(
            key: _viewKey,
            session: widget.session,
            taskId: widget.taskId,
            frame: DetailFrame.panel,
            openedFromAllView: widget.openedFromAllView,
            onClose: widget.onClose,
          ),
        ),
      ),
    );
  }
}
