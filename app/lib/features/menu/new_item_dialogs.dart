import 'package:flutter/material.dart';

import '../../app/screen_strings.dart' as str;

/// 「추가」 → 「새로 만들기」에서 고르는 것 (계약 단계 3, Q-a (가)). 폴더·필터 같은 나머지는 4A-2 이후.
enum NewItemKind { list, tag }

/// 「추가」를 눌렀을 때의 작은 창: 「새로 만들기」 한 줄을 누르면 「목록」·「태그」(태그 목록이 숨김이면 태그 없음)가 나온다.
Future<NewItemKind?> showAddMenuDialog(BuildContext context, {required bool showTags}) {
  return showDialog<NewItemKind>(context: context, builder: (_) => _AddMenuDialog(showTags: showTags));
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
          SimpleDialogOption(onPressed: () => setState(() => _expanded = true), child: const Text(str.menuCreateNew)),
        if (_expanded) ...[
          SimpleDialogOption(onPressed: () => Navigator.of(context).pop(NewItemKind.list), child: const Text(str.menuCreateList)),
          if (widget.showTags)
            SimpleDialogOption(onPressed: () => Navigator.of(context).pop(NewItemKind.tag), child: const Text(str.menuCreateTag)),
        ],
      ],
    );
  }
}

/// 이름 한 칸만 받는 작은 창 (Q-a (가)). 저장하면 입력한 글을 돌려주고 취소하면 null. 공백뿐이면 저장하지 않고 창을 둔다.
Future<String?> showNameDialog(BuildContext context, {required String title}) {
  return showDialog<String>(context: context, builder: (_) => _NameDialog(title: title));
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.title});

  final String title;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    if (_controller.text.trim().isEmpty) {
      return;
    }
    Navigator.of(context).pop(_controller.text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Semantics(
        label: str.a11yNameField,
        container: true,
        explicitChildNodes: true,
        child: TextField(
          controller: _controller,
          autofocus: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _save(),
          decoration: const InputDecoration(label: ExcludeSemantics(child: Text(str.nameFieldLabel)), border: OutlineInputBorder()),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text(str.dialogCancel)),
        // 3B 의 수정 창과 같은 이유로 container 노드로 둔다 (이름 `저장`).
        Semantics(
          label: str.a11ySave,
          container: true,
          button: true,
          onTap: _save,
          excludeSemantics: true,
          child: FilledButton(onPressed: _save, child: const Text(str.dialogSave)),
        ),
      ],
    );
  }
}
