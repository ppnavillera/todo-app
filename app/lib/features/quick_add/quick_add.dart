import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/layout.dart';
import '../../app/screen_strings.dart' as str;
import '../../core/rules/list_rules/tag_name.dart';
import '../../core/rules/policies/policies.dart';
import '../../core/rules/quick_add/draft.dart';
import '../../core/rules/quick_add/hash_tags.dart';
import '../../data/local/local_store.dart';
import '../../data/remote/remote.dart' show JsonRow;
import '../../platform/input_focus/input_focus.dart';
import '../task_detail/tag_widgets.dart' show liveTagNames;

/// 빠른 추가 (spec §5.7, F2, 캡처 `10`·`11`, 4A-1 단계 3 + 4B-2 단계 3): 「무엇을 하고 싶으신가요?」 칸·「#」 태그 단추·보내기.
/// 좁은 화면(폭 600 미만)은 아래 시트, 넓은 화면은 가운데 대화상자.
///
/// [onSubmit] 은 칸의 글을 저장하고 **만든 할 일의 ID** 를 돌려준다 (빈 제목 거절·저장소 오류면 null — 칸의 글은 그대로 둔다).
/// 저장하면 창은 열린 채 칸만 비워진다 ([quickAddKeepsOpenAfterSave]). 바깥을 누르거나 Esc 로 닫는다.
/// [resultMode] 이면(하위 할 일 추가) 저장하는 순간 창이 닫히면서 만든 ID 를 호출한 쪽에 돌려준다.
///
/// 입력 보관(ITEM-161, H-i): 아무것도 만들지 않고 닫으면 칸의 글을 [drafts] 의 [draftKey] 칸에 두었다가 다시 열 때 되살린다. 저장하면 비운다.
/// 닫기 전까지 칸의 글을 만지는 곳은 이 창뿐이다.
Future<String?> showQuickAdd(
  BuildContext context, {
  required bool wide,
  required Future<String?> Function(String text) onSubmit,
  required LocalStore store,
  required QuickAddDrafts drafts,
  QuickAddDraftKey draftKey = QuickAddDraftKey.general,
  bool resultMode = false,
}) {
  Widget panel() => _QuickAddPanel(
    onSubmit: onSubmit,
    store: store,
    drafts: drafts,
    draftKey: draftKey,
    resultMode: resultMode,
  );
  if (wide) {
    return showDialog<String?>(
      context: context,
      barrierColor: quickAddScrimColor,
      builder: (_) => Dialog(
        insetPadding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: quickAddDialogWidth),
          child: panel(),
        ),
      ),
    );
  }
  return showModalBottomSheet<String?>(
    context: context,
    isScrollControlled: true,
    showDragHandle: false,
    barrierColor: quickAddScrimColor,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
      ),
      child: panel(),
    ),
  );
}

class _QuickAddPanel extends StatefulWidget {
  const _QuickAddPanel({
    required this.onSubmit,
    required this.store,
    required this.drafts,
    required this.draftKey,
    required this.resultMode,
  });

  final Future<String?> Function(String text) onSubmit;
  final LocalStore store;
  final QuickAddDrafts drafts;
  final QuickAddDraftKey draftKey;
  final bool resultMode;

  @override
  State<_QuickAddPanel> createState() => _QuickAddPanelState();
}

class _QuickAddPanelState extends State<_QuickAddPanel> {
  late final TextEditingController _controller;
  final _focus = FocusNode();
  Timer? _refocusTimer;

  /// 만들어서 닫혔다: 닫을 때 글을 보관하지 않는다.
  bool _done = false;

  @override
  void initState() {
    super.initState();
    final restored = widget.drafts.restore(widget.draftKey);
    _controller = TextEditingController.fromValue(
      TextEditingValue(
        text: restored,
        selection: TextSelection.collapsed(offset: restored.length),
      ),
    );
  }

  @override
  void dispose() {
    _refocusTimer?.cancel();
    if (!_done) {
      widget.drafts.keep(widget.draftKey, _controller.text); // 비어 있으면 보관을 지운다
    }
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final id = await widget.onSubmit(_controller.text);
    if (id != null) {
      widget.drafts.clear(widget.draftKey); // 저장하면 비운다 (F2 4)
    }
    if (!mounted || id == null) {
      return;
    }
    if (widget.resultMode) {
      _done = true;
      Navigator.of(context).pop(id);
    } else if (quickAddKeepsOpenAfterSave) {
      _controller.clear();
      _focus.requestFocus();
    } else {
      _done = true;
      Navigator.of(context).pop();
    }
  }

  /// 「#」 단추: 커서 위치에 `#` 을 넣고 포커스를 칸에 둔다 (후보는 아래 칸이 글을 보고 띄운다).
  void _insertHash() {
    final selection = _controller.selection;
    final result = insertHashAt(
      _controller.text,
      selection.isValid ? selection.baseOffset : -1,
    );
    _controller.value = TextEditingValue(
      text: result.text,
      selection: TextSelection.collapsed(offset: result.cursor),
    );
    _returnFocusToField(result.cursor);
  }

  /// 단추를 누른 뒤 칸이 이어 칠 수 있게 포커스를 돌려준다 (웹 접근성 모드의 포커스 이탈은 `platform/input_focus` 가 다룬다, 필수 수정 1).
  void _returnFocusToField(int cursor) {
    _refocusTimer?.cancel();
    _refocusTimer = returnFocusToTextField(
      focusNode: _focus,
      controller: _controller,
      cursor: cursor,
    );
  }

  void _pickCandidate(HashToken token, String name) {
    final result = applyHashCandidate(_controller.text, token, name);
    _controller.value = TextEditingValue(
      text: result.text,
      selection: TextSelection.collapsed(offset: result.cursor),
    );
    _returnFocusToField(result.cursor);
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
                  hint: ExcludeSemantics(
                    child: Text(
                      str.quickAddHint,
                      style: TextStyle(color: Color(quickAddHintColor)),
                    ),
                  ),
                  border: InputBorder.none,
                ),
              ),
            ),
            // 칸 바로 아래 한 자리: 평소에는 빈 간격, 글 속 `#낱말` 에 커서가 있으면 같은 자리가 후보 카드로 바뀐다.
            // 입력 칸은 늘 같은 자리에 있고 이 자리만 바뀌므로 글을 치는 동안 칸의 접근성 구조가 달라지지 않는다.
            _HashCandidates(
              store: widget.store,
              controller: _controller,
              onPick: _pickCandidate,
            ),
            Row(
              children: [
                // 도구 줄 (H-g): 날짜·우선순위 단추는 그 기능이 생길 때 같은 줄에 더한다. 지금은 「#」 태그 단추 하나 (맨 왼쪽, 비교 예외).
                TextFieldTapRegion(
                  child: Semantics(
                    label: str.a11yQuickAddTag,
                    button: true,
                    onTap: _insertHash,
                    excludeSemantics: true,
                    child: IconButton(
                      onPressed: _insertHash,
                      icon: const Icon(Icons.tag),
                    ),
                  ),
                ),
                const Spacer(),
                Semantics(
                  label: str.a11yTaskAdd,
                  button: true,
                  onTap: () => unawaited(_submit()),
                  excludeSemantics: true,
                  child: IconButton.filled(
                    onPressed: () => unawaited(_submit()),
                    icon: const Icon(Icons.arrow_upward),
                    // 원본 캡처 `11` 의 가로로 긴 알약 (필수 수정 6). 눌리는 자리는 48 높이까지 그대로 둔다.
                    style: IconButton.styleFrom(
                      fixedSize: const Size(
                        quickAddSendButtonWidth,
                        quickAddSendButtonHeight,
                      ),
                      minimumSize: const Size(
                        quickAddSendButtonWidth,
                        quickAddSendButtonHeight,
                      ),
                      padding: EdgeInsets.zero,
                      shape: const StadiumBorder(),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 칸 글 속 `#낱말`(커서가 안에 있는 것) 뒤에 이어 칠 수 있는 기존 태그 후보. 없으면 빈 간격이다.
/// 후보를 눌러도 칸의 포커스(자판)를 뺏지 않는다.
class _HashCandidates extends StatelessWidget {
  const _HashCandidates({
    required this.store,
    required this.controller,
    required this.onPick,
  });

  final LocalStore store;
  final TextEditingController controller;
  final void Function(HashToken token, String name) onPick;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<JsonRow>>(
      stream: store.watchRows('tags'),
      builder: (context, snapshot) => ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final selection = controller.selection;
          final token = hashTokenAt(
            controller.text,
            selection.isValid ? selection.baseOffset : -1,
          );
          final query = token == null ? '' : tagKey(token.query);
          final names = token == null
              ? const <String>[]
              : [
                  for (final name in liveTagNames(
                    snapshot.data ?? const <JsonRow>[],
                  ))
                    if (query.isEmpty || tagKey(name).contains(query)) name,
                ];
          if (token == null || names.isEmpty) {
            return const SizedBox(height: quickAddToolGap);
          }
          return TextFieldTapRegion(
            child: Container(
              key: const Key('quick-add-tag-candidates'),
              margin: const EdgeInsets.symmetric(vertical: 4),
              constraints: const BoxConstraints(
                maxHeight: quickAddCandidateMaxHeight,
              ),
              decoration: BoxDecoration(
                color: quickAddCandidateBackground,
                borderRadius: BorderRadius.circular(popupCardRadius),
              ),
              child: Material(
                type: MaterialType.transparency,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final name in names)
                        Semantics(
                          label: str.a11yQuickAddTagCandidate(name),
                          button: true,
                          onTap: () => onPick(token, name),
                          excludeSemantics: true,
                          child: InkWell(
                            onTap: () => onPick(token, name),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                              child: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 16),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
