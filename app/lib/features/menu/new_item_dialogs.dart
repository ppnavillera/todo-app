import 'package:flutter/material.dart';

import '../../app/screen_strings.dart' as str;
import '../../app/unsaved_texts.dart';
import '../common/name_text_field.dart';

/// 「추가」 → 「새로 만들기」에서 고르는 것 (계약 단계 3, Q-a (가)). 폴더·필터 같은 나머지는 4A-2 이후.
enum NewItemKind { list, tag }

/// 「추가」를 눌렀을 때의 작은 창: 「새로 만들기」 한 줄을 누르면 「목록」·「태그」(태그 목록이 숨김이면 태그 없음)가 나온다.
Future<NewItemKind?> showAddMenuDialog(
  BuildContext context, {
  required bool showTags,
}) {
  return showDialog<NewItemKind>(
    context: context,
    builder: (_) => _AddMenuDialog(showTags: showTags),
  );
}

class _AddMenuDialog extends StatefulWidget {
  const _AddMenuDialog({required this.showTags});

  final bool showTags;

  @override
  State<_AddMenuDialog> createState() => _AddMenuDialogState();
}

class _AddMenuDialogState extends State<_AddMenuDialog> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return SimpleDialog(
      title: _expanded ? const Text(str.menuCreateNew) : null,
      children: [
        if (!_expanded)
          SimpleDialogOption(
            onPressed: () => setState(() => _expanded = true),
            child: const Text(str.menuCreateNew),
          ),
        if (_expanded) ...[
          SimpleDialogOption(
            onPressed: () => Navigator.of(context).pop(NewItemKind.list),
            child: const Text(str.menuCreateList),
          ),
          if (widget.showTags)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(NewItemKind.tag),
              child: const Text(str.menuCreateTag),
            ),
        ],
      ],
    );
  }
}

/// 이름 한 칸만 받는 작은 창 (Q-a (가)). 저장하면 입력한 글을 돌려주고 취소하면 null. 공백뿐이면 저장하지 않고 창을 둔다.
/// [draft] 는 세션이 끊겨 닫힐 때 칸의 글을 맡기는 곳이다: 다시 열면 [initial] 대신 그 글이 보인다.
/// [initial] 은 이름 바꾸기에서 처음 채워 둘 글. [validate] 가 안내 글을 돌려주면(예: 이미 있는 태그 이름) 창을 닫지 않고 그 글을 보인다.
Future<String?> showNameDialog(
  BuildContext context, {
  required String title,
  String initial = '',
  String? Function(String text)? validate,
  DraftSlot? draft,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _NameDialog(
      title: title,
      initial: initial,
      validate: validate,
      draft: draft,
    ),
  );
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({
    required this.title,
    required this.initial,
    required this.validate,
    required this.draft,
  });

  final String title;
  final String initial;
  final String? Function(String text)? validate;
  final DraftSlot? draft;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.draft?.take() ?? widget.initial,
  );
  String? _error;

  @override
  void dispose() {
    if (widget.draft case final draft? when draft.ending) {
      draft.keep(_controller.text, initial: widget.initial);
    }
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    if (_controller.text.trim().isEmpty) {
      return;
    }
    final error = widget.validate?.call(_controller.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(_controller.text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NameTextField(controller: _controller, onSubmitted: _save),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                liveRegion: true,
                label: _error,
                container: true,
                excludeSemantics: true,
                child: Text(
                  _error!,
                  key: const Key('name-dialog-error'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(str.dialogCancel),
        ),
        // 3B 의 수정 창과 같은 이유로 container 노드로 둔다 (이름 `저장`).
        Semantics(
          label: str.a11ySave,
          container: true,
          button: true,
          onTap: _save,
          excludeSemantics: true,
          child: FilledButton(
            onPressed: _save,
            child: const Text(str.dialogSave),
          ),
        ),
      ],
    );
  }
}
