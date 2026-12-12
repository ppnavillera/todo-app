import 'dart:async';

import 'package:flutter/material.dart';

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
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    enableDrag: false, // 끌기는 이 틀의 띠가 받는다 (기본 끌기와 경쟁하지 않게)
    backgroundColor: Colors.transparent,
    barrierColor: detailScrimColor,
    builder: (_) => _DetailSheetFrame(session: session, taskId: taskId),
  );
}

/// 폭 600~1199: 가운데 팝업으로 상세를 연다 (바깥을 누르거나 Esc·뒤로가기·← 로 닫는다).
Future<void> showTaskDetailPopup(
  BuildContext context, {
  required SyncSession session,
  required String taskId,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: detailScrimColor,
    builder: (dialogContext) {
      final size = MediaQuery.sizeOf(dialogContext);
      return Dialog(
        insetPadding: const EdgeInsets.all(24),
        backgroundColor: Colors.white,
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: detailPopupWidth,
          height: size.height * detailPopupHeightFraction,
          child: TaskDetailView(
            session: session,
            taskId: taskId,
            frame: DetailFrame.popup,
            onClose: () => Navigator.of(dialogContext).pop(),
          ),
        ),
      );
    },
  );
}

class _DetailSheetFrame extends StatefulWidget {
  const _DetailSheetFrame({required this.session, required this.taskId});

  final SyncSession session;
  final String taskId;

  @override
  State<_DetailSheetFrame> createState() => _DetailSheetFrameState();
}

class _DetailSheetFrameState extends State<_DetailSheetFrame> {
  bool _expanded = false;
  double _drag = 0;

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
        setState(() => _expanded = true);
      }
    } else if (down) {
      if (_expanded) {
        setState(() => _expanded = false);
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
        child: Padding(
          padding: EdgeInsets.only(top: _expanded ? media.padding.top : 0),
          child: TaskDetailView(
            session: widget.session,
            taskId: widget.taskId,
            frame: _expanded ? DetailFrame.fullScreen : DetailFrame.sheet,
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
class DetailPanel extends StatelessWidget {
  const DetailPanel({
    super.key,
    required this.session,
    required this.taskId,
    required this.onClose,
  });

  final SyncSession session;
  final String taskId;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: detailPanelWidth,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(left: BorderSide(color: Color(0xFFE3E4E8))),
        ),
        child: TaskDetailView(
          session: session,
          taskId: taskId,
          frame: DetailFrame.panel,
          onClose: onClose,
        ),
      ),
    );
  }
}
