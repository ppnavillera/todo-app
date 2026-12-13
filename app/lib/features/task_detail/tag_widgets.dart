import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/screen_strings.dart' as str;
import '../../core/rules/list_rules/tag_name.dart';
import '../../data/local/local_store.dart';
import '../../data/remote/remote.dart';
import '../common/labeled_text_field.dart';

/// 지워지지 않은 태그 이름들 (이름 순, 대소문자 무시).
List<String> liveTagNames(Iterable<JsonRow> rows) {
  final names = [
    for (final row in rows)
      if (row['deleted_at'] == null && row['name'] is String)
        row['name']! as String,
  ]..sort((a, b) => tagKey(a).compareTo(tagKey(b)));
  return names;
}

/// 입력 막대 위의 태그 입력 줄 (spec §5.11.11, 캡처 `17`): 입력 칸 `태그`(힌트 「태그를 입력하세요」)와 기존 태그 후보.
/// 이름을 넣고 Enter 하면 [onAttach] 로 붙인다. 후보를 누르면 그 이름으로 붙인다.
class TagInputRow extends StatefulWidget {
  const TagInputRow({
    super.key,
    required this.store,
    required this.attached,
    required this.onAttach,
  });

  final LocalStore store;

  /// 이미 붙은 태그 이름들 (후보에서 뺀다).
  final List<String> attached;
  final Future<void> Function(String name) onAttach;

  @override
  State<TagInputRow> createState() => _TagInputRowState();
}

class _TagInputRowState extends State<TagInputRow> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _attach(String name) async {
    await widget.onAttach(name);
    if (mounted) {
      _controller.clear();
      setState(() {});
      _focus.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LabeledTextField(
            label: str.a11yTagField,
            hint: str.tagFieldHint,
            controller: _controller,
            focusNode: _focus,
            autofocus: true,
            onChanged: (_) => setState(() {}),
            onSubmitted: (value) {
              if (normalizeTagName(value) != null) {
                unawaited(_attach(value));
              }
            },
            textInputAction: TextInputAction.done,
            style: const TextStyle(fontSize: 16),
          ),
          StreamBuilder<List<JsonRow>>(
            stream: widget.store.watchRows('tags'),
            builder: (context, snapshot) {
              final query = tagKey(_controller.text);
              final taken = {for (final a in widget.attached) tagKey(a)};
              final candidates = [
                for (final name in liveTagNames(
                  snapshot.data ?? const <JsonRow>[],
                ))
                  if (!taken.contains(tagKey(name)) &&
                      (query.isEmpty || tagKey(name).contains(query)))
                    name,
              ];
              if (candidates.isEmpty) {
                return const SizedBox.shrink();
              }
              return Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final name in candidates)
                      Semantics(
                        label: str.a11yTagCandidate(name),
                        button: true,
                        onTap: () => unawaited(_attach(name)),
                        excludeSemantics: true,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => unawaited(_attach(name)),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: const Color(0xFFD3CFFC),
                              ),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              name,
                              style: const TextStyle(
                                fontSize: 15,
                                color: Color(0xFF222222),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// 「태그 추가」 창 (캡처 `17b`): 새 태그 이름 입력 + 기존 태그 체크 목록 + 취소·확인.
/// 붙이고 **떼는** 창이다. 확인하면 체크된 이름들(새로 쓴 이름 포함)을 돌려주고, 취소하면 null.
Future<List<String>?> showTagDialog(
  BuildContext context, {
  required LocalStore store,
  required List<String> attached,
}) => showDialog<List<String>>(
  context: context,
  builder: (_) => _TagDialog(store: store, attached: attached),
);

class _TagDialog extends StatefulWidget {
  const _TagDialog({required this.store, required this.attached});

  final LocalStore store;
  final List<String> attached;

  @override
  State<_TagDialog> createState() => _TagDialogState();
}

class _TagDialogState extends State<_TagDialog> {
  final _name = TextEditingController();
  late final List<String> _checked = [...widget.attached];

  /// 이 창에서 새로 쓴 이름들 (아직 서버에 없는 태그).
  final List<String> _added = [];

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool _isChecked(String name) =>
      _checked.any((c) => tagKey(c) == tagKey(name));

  void _toggle(String name) {
    setState(() {
      if (_isChecked(name)) {
        _checked.removeWhere((c) => tagKey(c) == tagKey(name));
      } else {
        _checked.add(name);
      }
    });
  }

  /// 새 이름을 쓰고 Enter: 기존 태그와 같은 이름(대소문자만 다름)이면 그 태그를 체크하고, 아니면 새 이름을 더해 체크한다.
  void _addName(List<String> existing) {
    final name = normalizeTagName(_name.text);
    if (name == null) {
      return;
    }
    final same = [
      ...existing,
      ..._added,
    ].where((e) => tagKey(e) == tagKey(name)).firstOrNull;
    setState(() {
      if (same != null) {
        if (!_isChecked(same)) {
          _checked.add(same);
        }
      } else {
        _added.add(name);
        _checked.add(name);
      }
      _name.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<JsonRow>>(
      stream: widget.store.watchRows('tags'),
      builder: (context, snapshot) {
        final existing = liveTagNames(snapshot.data ?? const <JsonRow>[]);
        // 붙어 있지만 목록에 없는 이름(태그 행이 아직 오지 않은 것)도 보인다.
        final names = <String>[
          ...existing,
          for (final n in [...widget.attached, ..._added])
            if (!existing.any((e) => tagKey(e) == tagKey(n))) n,
        ];
        return AlertDialog(
          title: Semantics(
            container: true,
            label: str.tagAddTitle,
            excludeSemantics: true,
            child: const Text(str.tagAddTitle),
          ),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LabeledTextField(
                  label: str.a11yNewTagName,
                  hint: str.newTagFieldHint,
                  controller: _name,
                  onSubmitted: (_) => _addName(existing),
                  textInputAction: TextInputAction.done,
                  style: const TextStyle(fontSize: 16),
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        for (final name in names)
                          Semantics(
                            label: str.a11yTagChoice(name),
                            checked: _isChecked(name),
                            onTap: () => _toggle(name),
                            excludeSemantics: true,
                            child: InkWell(
                              onTap: () => _toggle(name),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      _isChecked(name)
                                          ? Icons.check_box
                                          : Icons.check_box_outline_blank,
                                      color: const Color(0xFF8B8D96),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        name,
                                        style: const TextStyle(fontSize: 16),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(str.dialogCancel),
            ),
            TextButton(
              onPressed: () {
                // 쓰다 만 이름이 있으면 같이 더한다.
                if (normalizeTagName(_name.text) != null) {
                  _addName(existing);
                }
                Navigator.of(context).pop([..._checked]);
              },
              child: const Text(str.dialogOk),
            ),
          ],
        );
      },
    );
  }
}
