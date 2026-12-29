/// 선택한 할 일에 한꺼번에 하는 것의 창: 「태그 추가」(`6-20`, **더하기**)와 「중요도 설정」.
library;

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../app/screen_strings.dart' as str;
import '../../core/rules/list_rules/tag_name.dart';
import '../common/labeled_text_field.dart';
import '../task_list/task_row.dart';
import 'closed_strings.dart' as cs;

/// 더할 태그 이름들(입력 칸에 쓰다 만 새 이름 포함). 취소면 null. 하나도 안 골랐으면 빈 목록.
///
/// 상세의 「태그 추가」 창(`17b`, 붙이고 떼기)과 달리 처음에 아무것도 체크돼 있지 않고 **더하기만** 한다.
Future<List<String>?> showBulkTagDialog(
  BuildContext context, {
  required List<String> existing,
}) => showDialog<List<String>>(
  context: context,
  barrierColor: popupScrimColor,
  builder: (_) => _BulkTagDialog(existing: existing),
);

class _BulkTagDialog extends StatefulWidget {
  const _BulkTagDialog({required this.existing});

  final List<String> existing;

  @override
  State<_BulkTagDialog> createState() => _BulkTagDialogState();
}

class _BulkTagDialogState extends State<_BulkTagDialog> {
  final _name = TextEditingController();
  final _checked = <String>[];
  final _added = <String>[];

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool _isChecked(String name) =>
      _checked.any((c) => tagKey(c) == tagKey(name));

  void _toggle(String name) => setState(() {
    if (_isChecked(name)) {
      _checked.removeWhere((c) => tagKey(c) == tagKey(name));
    } else {
      _checked.add(name);
    }
  });

  /// 같은 이름(대소문자만 다름)이 있으면 그것을 체크하고, 아니면 새 이름을 더해 체크한다.
  void _addName() {
    final name = normalizeTagName(_name.text);
    if (name == null) {
      return;
    }
    final same = [
      ...widget.existing,
      ..._added,
    ].where((e) => tagKey(e) == tagKey(name)).firstOrNull;
    setState(() {
      if (same == null) {
        _added.add(name);
      }
      if (!_isChecked(same ?? name)) {
        _checked.add(same ?? name);
      }
      _name.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    const buttonStyle = TextStyle(fontSize: 16, fontWeight: FontWeight.w700);
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 40),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                str.tagAddTitle,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: popupTextColor,
                ),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: popupDialogFieldBackground,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: LabeledTextField(
                  label: str.a11yNewTagName,
                  hint: str.tagFieldHint,
                  controller: _name,
                  onSubmitted: (_) => _addName(),
                  textInputAction: TextInputAction.done,
                  style: const TextStyle(fontSize: 16),
                ),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      for (final name in [...widget.existing, ..._added])
                        Semantics(
                          container: true,
                          label: str.a11yTagChoice(name),
                          checked: _isChecked(name),
                          onTap: () => _toggle(name),
                          excludeSemantics: true,
                          child: InkWell(
                            onTap: () => _toggle(name),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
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
                    child: const Text(str.dialogCancel, style: buttonStyle),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () {
                      _addName();
                      Navigator.of(context).pop([..._checked]);
                    },
                    child: const Text(str.dialogOk, style: buttonStyle),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 고른 중요도(5·3·1·0). 닫으면 null.
Future<int?> showBulkPriorityDialog(BuildContext context) => showDialog<int>(
  context: context,
  barrierColor: popupScrimColor,
  builder: (dialog) => SimpleDialog(
    backgroundColor: Colors.white,
    surfaceTintColor: Colors.transparent,
    title: const Text(
      cs.morePriority,
      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
    ),
    children: [
      for (final entry in str.priorityGroupNames.entries)
        Semantics(
          container: true,
          button: true,
          label: str.a11yPriorityChoice(entry.key),
          onTap: () => Navigator.of(dialog).pop(entry.key),
          excludeSemantics: true,
          child: SimpleDialogOption(
            onPressed: () => Navigator.of(dialog).pop(entry.key),
            child: Row(
              children: [
                Icon(Icons.flag, color: priorityColorOf(entry.key)),
                const SizedBox(width: 12),
                Text(entry.value, style: const TextStyle(fontSize: 16)),
              ],
            ),
          ),
        ),
    ],
  ),
);
