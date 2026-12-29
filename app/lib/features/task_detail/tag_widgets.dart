import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app_theme.dart';
import '../../app/layout.dart';
import '../../app/screen_strings.dart' as str;
import '../../app/unsaved_texts.dart';
import '../../core/rules/list_rules/tag_name.dart';
import '../../data/local/local_store.dart';
import '../../data/remote/remote.dart';
import '../../platform/input_focus/input_focus.dart';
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

/// 한 줄 칸은 `\n` 만 지운다. 윈도우에서 복사한 글의 `\r` 도 이름에 넣지 않는다.
final TextInputFormatter _noCarriageReturn = FilteringTextInputFormatter.deny(
  '\r',
);

/// 입력 막대 자리의 태그 입력 칸 (spec §5.11.11, 캡처 `17`): 회색으로 채운 칸 `태그`(힌트 「태그를 입력하세요」).
/// 이름을 넣고 Enter 하면 [onAttach] 로 붙인다. 기존 태그 후보는 [TagCandidateCard] 가 칸 위에 띄운다.
class TagInputField extends StatelessWidget {
  const TagInputField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onAttach,
    this.inputAction = keepTypingInputAction,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onAttach;

  /// 칸의 자판 동작. 시험이 바꿔 끼우는 자리다(기본값 = 실제 구현).
  final TextInputAction Function() inputAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('tag-field-box'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: popupFieldBackground,
        borderRadius: BorderRadius.circular(8),
      ),
      child: LabeledTextField(
        label: str.a11yTagField,
        hint: str.tagFieldHint,
        controller: controller,
        focusNode: focusNode,
        // 여러 줄 칸이면 자판의 Enter 가 줄을 바꾼다 (Q260). 한 줄 칸은 붙여 넣은 줄바꿈도 지운다.
        maxLines: 1,
        inputFormatters: [_noCarriageReturn],
        // 기본 동작은 Enter 에 칸의 포커스를 뺀다: 붙이기를 기다리는 사이, 또는 빈 칸의 Enter 뒤에 친 글이 갈 곳이 없어진다 (Q256).
        onEditingComplete: controller.clearComposing,
        onSubmitted: (value) {
          if (normalizeTagName(value) != null) {
            onAttach(value);
          }
        },
        textInputAction: inputAction(),
        style: const TextStyle(fontSize: 16),
      ),
    );
  }
}

/// 태그 입력 칸 위에 뜨는 후보 카드 (캡처 `17`): 친 글자를 담은, 아직 안 붙은 태그를 한 줄에 하나씩. 없으면 아무것도 그리지 않는다.
/// 상세 화면 안의 겹침(Stack)에 놓는다 — 카드 크기만 차지해 바깥의 누름을 가로채지 않는다.
class TagCandidateCard extends StatelessWidget {
  const TagCandidateCard({
    super.key,
    required this.store,
    required this.controller,
    required this.attached,
    required this.onAttach,
  });

  final LocalStore store;
  final TextEditingController controller;

  /// 이미 붙은 태그 이름들 (후보에서 뺀다).
  final List<String> attached;
  final ValueChanged<String> onAttach;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<JsonRow>>(
      stream: store.watchRows('tags'),
      builder: (context, snapshot) => ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final query = tagKey(controller.text);
          final taken = {for (final a in attached) tagKey(a)};
          final candidates = [
            for (final name in liveTagNames(snapshot.data ?? const <JsonRow>[]))
              if (!taken.contains(tagKey(name)) &&
                  (query.isEmpty || tagKey(name).contains(query)))
                name,
          ];
          if (candidates.isEmpty) {
            return const SizedBox.shrink();
          }
          // 후보를 눌러도 입력 칸의 포커스(자판)를 뺏지 않는다.
          return TextFieldTapRegion(
            child: Container(
              key: const Key('tag-candidate-card'),
              width: tagCandidateCardWidth,
              constraints: const BoxConstraints(
                maxHeight: tagCandidateCardMaxHeight,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(popupCardRadius),
                boxShadow: const [
                  BoxShadow(
                    color: popupShadowColor,
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Material(
                type: MaterialType.transparency,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final name in candidates)
                        Semantics(
                          label: str.a11yTagCandidate(name),
                          button: true,
                          onTap: () => onAttach(name),
                          excludeSemantics: true,
                          child: InkWell(
                            onTap: () => onAttach(name),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 10,
                              ),
                              child: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 16,
                                  color: popupTextColor,
                                ),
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

/// 「태그 추가」 창 (캡처 `17b`): 새 태그 이름 입력 + 기존 태그 체크 목록 + 취소·확인.
/// 붙이고 **떼는** 창이다. 확인하면 체크된 이름들(새로 쓴 이름 포함)을 돌려주고, 취소하면 null.
Future<List<String>?> showTagDialog(
  BuildContext context, {
  required LocalStore store,
  required List<String> attached,
  DraftSlot? draft,
  DraftSlot? addedDraft,
}) => showDialog<List<String>>(
  context: context,
  barrierColor: popupScrimColor,
  builder: (_) => _TagDialog(
    store: store,
    attached: attached,
    draft: draft,
    addedDraft: addedDraft,
  ),
);

class _TagDialog extends StatefulWidget {
  const _TagDialog({
    required this.store,
    required this.attached,
    required this.draft,
    required this.addedDraft,
  });

  final LocalStore store;
  final List<String> attached;

  /// 세션이 끊길 때 맡기는 곳: 새 이름 칸의 글, Enter 로 더해 둔 새 이름들(줄바꿈으로 잇는다).
  final DraftSlot? draft;
  final DraftSlot? addedDraft;

  @override
  State<_TagDialog> createState() => _TagDialogState();
}

class _TagDialogState extends State<_TagDialog> {
  final _name = TextEditingController();
  late final List<String> _checked = [...widget.attached];

  /// 이 창에서 새로 쓴 이름들 (아직 서버에 없는 태그).
  final List<String> _added = [];

  @override
  void initState() {
    super.initState();
    _name.text = widget.draft?.take() ?? '';
    for (final name in widget.addedDraft?.take()?.split('\n') ?? <String>[]) {
      _added.add(name);
      if (!_isChecked(name)) {
        _checked.add(name);
      }
    }
  }

  @override
  void dispose() {
    if (widget.draft case final draft? when draft.ending) {
      draft.keep(_name.text);
      widget.addedDraft?.keep(_added.where(_isChecked).join('\n'));
    }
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
        return Dialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 40,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(popupSheetTopRadius),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: popupDialogMaxWidth),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    container: true,
                    label: str.tagAddTitle,
                    excludeSemantics: true,
                    child: const Text(
                      str.tagAddTitle,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: popupTextColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    key: const Key('tag-dialog-field-box'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: popupDialogFieldBackground,
                      borderRadius: BorderRadius.circular(popupCardRadius),
                    ),
                    child: LabeledTextField(
                      label: str.a11yNewTagName,
                      hint: str.newTagFieldHint,
                      controller: _name,
                      maxLines: 1,
                      inputFormatters: [_noCarriageReturn],
                      onSubmitted: (_) => _addName(existing),
                      textInputAction: TextInputAction.done,
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                  const SizedBox(height: 12),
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
                                        color: _isChecked(name)
                                            ? appPrimaryColor
                                            : popupIconColor,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          name,
                                          style: const TextStyle(
                                            fontSize: 16,
                                            color: popupTextColor,
                                          ),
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
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text(
                          str.dialogCancel,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () {
                          // 쓰다 만 이름이 있으면 같이 더한다.
                          if (normalizeTagName(_name.text) != null) {
                            _addName(existing);
                          }
                          Navigator.of(context).pop([..._checked]);
                        },
                        child: const Text(
                          str.dialogOk,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
