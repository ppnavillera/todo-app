import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/layout.dart';
import '../../app/screen_strings.dart' as str;
import '../../core/rules/policies/policies.dart';

/// 힌트 글자색 (캡처 `10-quickadd-empty` 의 연한 회색).
const Color quickAddHintColor = Color(0xFFBDBEC6);

/// 빠른 추가 최소판 (4A-1 단계 3, spec §5.7, 캡처 `10-quickadd-empty`): 「무엇을 하고 싶으신가요?」 칸과 보내기. 제목만.
/// 좁은 화면(폭 600 미만)은 아래 시트, 넓은 화면은 가운데 대화상자. 도구 줄·초기값·입력 보관은 4B.
///
/// [onSubmit] 은 칸의 글을 저장하고 저장했는지 돌려준다 (빈 제목 거절·저장소 오류면 false — 칸의 글은 그대로 둔다).
/// 저장하면 창은 열린 채 칸만 비운다 ([quickAddKeepsOpenAfterSave]). 바깥을 누르거나 Esc 로 닫는다.
Future<void> showQuickAdd(BuildContext context, {required bool wide, required Future<bool> Function(String text) onSubmit}) {
  if (wide) {
    return showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        insetPadding: const EdgeInsets.all(24),
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: quickAddDialogWidth), child: _QuickAddPanel(onSubmit: onSubmit)),
      ),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: false,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(sheetContext).viewInsets.bottom),
      child: _QuickAddPanel(onSubmit: onSubmit),
    ),
  );
}

class _QuickAddPanel extends StatefulWidget {
  const _QuickAddPanel({required this.onSubmit});

  final Future<bool> Function(String text) onSubmit;

  @override
  State<_QuickAddPanel> createState() => _QuickAddPanelState();
}

class _QuickAddPanelState extends State<_QuickAddPanel> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final saved = await widget.onSubmit(_controller.text);
    if (!mounted || !saved) {
      return;
    }
    if (quickAddKeepsOpenAfterSave) {
      _controller.clear();
      _focus.requestFocus();
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: str.a11yQuickAdd,
      container: true,
      explicitChildNodes: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              label: str.a11yNewTaskTitle,
              child: TextField(
                controller: _controller,
                focusNode: _focus,
                autofocus: true,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => unawaited(_submit()),
                // 힌트 글자는 접근성 이름에 섞이지 않게 뺀다 (이름은 `새 할 일 제목` 그대로).
                decoration: const InputDecoration(
                  hint: ExcludeSemantics(child: Text(str.quickAddHint, style: TextStyle(color: quickAddHintColor))),
                  border: InputBorder.none,
                ),
              ),
            ),
            const SizedBox(height: 28),
            Align(
              alignment: Alignment.centerRight,
              child: Semantics(
                label: str.a11yTaskAdd,
                button: true,
                onTap: () => unawaited(_submit()),
                excludeSemantics: true,
                child: IconButton.filled(onPressed: () => unawaited(_submit()), icon: const Icon(Icons.arrow_upward)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
