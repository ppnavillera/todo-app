import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/screen_strings.dart' as str;

/// 목록 화면 밖에서 완료한 것. 같은 할 일을 다시 완료해도 알 수 있게 새 객체를 넘긴다.
class CompletedElsewhere {
  CompletedElsewhere(this.taskId);

  final String taskId;
}

/// 완료 직후 안내 줄이 떠 있는지와 「되돌리기」를 눌렀을 때 할 일 (ITEM-185). 값이 있으면 안내가 보인다.
///
/// 안내 줄은 서랍(메뉴)과 그 가림막 **위**에 떠야 한다 (4A-2 계약 단계 4, Q100). 서랍은 위쪽 틀의 `Scaffold` 에 있으므로
/// 좁은 화면에서는 그 틀이 이 줄(`CompleteNoticeLayer`)을 `Scaffold` 위에 겹쳐 그리고, 넓은 화면은 목록 화면 안에서 그린다.
/// `OverlayPortal` 로 그리면 안드로이드 접근성 트리에서 이 줄이 사라졌다 (검수 2회차 필수 수정 2) — 일반 위젯 겹침으로 둔다.
class CompleteNoticeHost extends ValueNotifier<VoidCallback?> {
  CompleteNoticeHost() : super(null);

  bool _disposed = false;

  /// 화면이 사라진 뒤 한 박자 늦게 안내를 비운다 (그려지는 도중에 알림을 보내지 않으려고). 이미 버려졌으면 아무 일도 없다.
  void clearLater() {
    scheduleMicrotask(() {
      if (!_disposed) {
        value = null;
      }
    });
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// 안내 줄 오른쪽 여백: 「+」 단추가 있는 화면은 단추 자리를 비운다.
const double completeNoticeRightGapWithAdd = 88;
const double completeNoticeRightGap = 16;

/// 안내 줄을 아래 왼쪽에 그린다. 「+」 단추 자리(`rightGap`)를 비운다. 부모 `Stack` 의 전체 크기를 쓰지만 안내 줄 밖은 눌림을 막지 않는다.
class CompleteNoticeLayer extends StatelessWidget {
  const CompleteNoticeLayer({
    super.key,
    required this.host,
    required this.rightGap,
    this.bottomLift = 0,
  });

  final CompleteNoticeHost host;

  /// 오른쪽 여백 (「+」 단추가 있으면 88, 없으면 16).
  final double rightGap;

  /// 아래 여백에 더하는 높이 (서랍 맨 아래 줄을 덮지 않게, 좁은 화면만).
  final double bottomLift;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Positioned.fill(
      child: Align(
        alignment: Alignment.bottomLeft,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            0,
            rightGap,
            16 + bottomInset + bottomLift,
          ),
          child: ValueListenableBuilder<VoidCallback?>(
            valueListenable: host,
            builder: (context, onUndo, _) => onUndo == null
                ? const SizedBox.shrink()
                : CompleteNoticeLine(onUndo: onUndo),
          ),
        ),
      ),
    );
  }
}

/// 완료 직후 안내 줄 (접근성 이름 `완료 안내`): 본문 「작업이 완료되었습니다.」 [추정] + 단추 「되돌리기」 (ITEM-185).
class CompleteNoticeLine extends StatelessWidget {
  const CompleteNoticeLine({super.key, required this.onUndo});

  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: str.a11yCompleteNotice,
      container: true,
      explicitChildNodes: true,
      child: Material(
        color: const Color(0xFF323232),
        elevation: 4,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  str.taskCompletedNotice,
                  key: const Key('complete-notice'),
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                ),
              ),
              Semantics(
                container: true,
                label: str.a11yUndo,
                button: true,
                onTap: onUndo,
                excludeSemantics: true,
                child: TextButton(
                  onPressed: onUndo,
                  child: const Text(
                    str.undoButton,
                    style: TextStyle(color: Color(0xFF8AB4F8)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
