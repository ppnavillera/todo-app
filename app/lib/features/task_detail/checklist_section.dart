import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/screen_strings.dart' as str;
import '../../data/remote/remote.dart';
import '../common/labeled_text_field.dart';

/// 체크리스트 항목 목록과 「항목 추가」 줄 (spec §5.4·§5.5, 4B-1 단계 4, ITEM-147·149).
///
/// - 줄마다 체크 상자(`{제목} 체크`·`{제목} 체크 해제`)와 제목 칸(`항목 제목`). 제목을 고치고 포커스를 벗어나거나 Enter 를 치면 저장하고,
///   비우고 벗어나면 삭제 표시한다 (H-i). 순서 끌기·손잡이는 없다.
/// - 줄 순서는 부모가 정해서 넘긴다 (체크한 항목은 아래로, `checklist_order.dart`). 이 위젯은 저장 순서를 모른다.
/// - 입력 칸은 모두 `LabeledTextField` 라 글을 치는 동안 접근성 구조가 바뀌지 않는다 (A16).
class ChecklistSection extends StatefulWidget {
  const ChecklistSection({
    super.key,
    required this.items,
    required this.onToggle,
    required this.onRename,
    required this.onAdd,
    required this.formatter,
  });

  /// 보일 순서대로의 항목 행.
  final List<JsonRow> items;
  final void Function(String id, bool checked) onToggle;
  final void Function(String id, String title) onRename;

  /// 항목 추가: 넣었으면 true (입력 칸을 비운다), 막혔으면 false (글을 그대로 둔다).
  final Future<bool> Function(String title) onAdd;
  final TextInputFormatter formatter;

  @override
  State<ChecklistSection> createState() => _ChecklistSectionState();
}

class _ChecklistSectionState extends State<ChecklistSection> {
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, FocusNode> _focus = {};
  final _add = TextEditingController();
  final _addFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(ChecklistSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    for (final f in _focus.values) {
      f.dispose();
    }
    _add.dispose();
    _addFocus.dispose();
    super.dispose();
  }

  /// 항목마다 글 칸·포커스를 맞춘다 (없는 항목의 것은 정리). 칸에 포커스가 없으면 행의 제목으로 맞춘다.
  void _sync() {
    final ids = {for (final item in widget.items) item['id']! as String};
    for (final id in _controllers.keys.toList()) {
      if (!ids.contains(id)) {
        _controllers.remove(id)!.dispose();
        _focus.remove(id)!.dispose();
      }
    }
    for (final item in widget.items) {
      final id = item['id']! as String;
      final title = '${item['title'] ?? ''}';
      final controller = _controllers[id];
      if (controller == null) {
        _controllers[id] = TextEditingController(text: title);
        final node = FocusNode();
        node.addListener(() {
          if (!node.hasFocus) {
            _commit(id);
          }
        });
        _focus[id] = node;
      } else if (!(_focus[id]?.hasFocus ?? false) && controller.text != title) {
        controller.value = TextEditingValue(
          text: title,
          selection: TextSelection.collapsed(offset: title.length),
        );
      }
    }
  }

  /// 포커스를 벗어났거나 Enter: 바뀐 제목을 저장 (비면 삭제 표시). 행이 이미 사라졌으면 아무것도 하지 않는다.
  void _commit(String id) {
    final controller = _controllers[id];
    final row = widget.items.where((i) => i['id'] == id).firstOrNull;
    if (controller == null || row == null) {
      return;
    }
    final text = controller.text.trim();
    if (text == '${row['title'] ?? ''}') {
      return;
    }
    widget.onRename(id, text);
  }

  Future<void> _submitAdd(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return;
    }
    if (await widget.onAdd(trimmed)) {
      _add.clear();
    }
    if (mounted) {
      _addFocus.requestFocus(); // 계속 다음 항목을 입력할 수 있다
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [for (final item in widget.items) _row(item), _addRow()],
    );
  }

  Widget _row(JsonRow item) {
    final id = item['id']! as String;
    final checked = item['is_checked'] == true;
    final title = '${item['title'] ?? ''}';
    return Container(
      key: ValueKey(id),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFEDEEF1))),
      ),
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Semantics(
            label: checked
                ? str.a11yItemUncheck(title)
                : str.a11yItemCheck(title),
            button: true,
            onTap: () => widget.onToggle(id, !checked),
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => widget.onToggle(id, !checked),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: checked ? const Color(0xFFE3E4E8) : null,
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(
                      color: const Color(0xFFC4C6CC),
                      width: 1.6,
                    ),
                  ),
                  child: checked
                      ? const Icon(Icons.check, size: 14, color: Colors.white)
                      : null,
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: LabeledTextField(
              label: str.a11yItemTitle,
              hint: '',
              controller: _controllers[id]!,
              focusNode: _focus[id],
              onSubmitted: (_) => _commit(id),
              inputFormatters: [
                FilteringTextInputFormatter.singleLineFormatter,
                widget.formatter,
              ],
              style: TextStyle(
                fontSize: 17,
                color: checked
                    ? const Color(0xFFBDBEC6)
                    : const Color(0xFF222222),
              ),
              textInputAction: TextInputAction.done,
              maxLines: 1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _addRow() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          const ExcludeSemantics(
            child: Padding(
              padding: EdgeInsets.all(8),
              child: Icon(Icons.add, size: 20, color: Color(0xFFABADAD)),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: LabeledTextField(
              label: str.a11yItemAdd,
              hint: str.itemAddHint,
              controller: _add,
              focusNode: _addFocus,
              onSubmitted: (text) => unawaited(_submitAdd(text)),
              inputFormatters: [
                FilteringTextInputFormatter.singleLineFormatter,
                widget.formatter,
              ],
              style: const TextStyle(fontSize: 17, color: Color(0xFF222222)),
              textInputAction: TextInputAction.done,
              maxLines: 1,
            ),
          ),
        ],
      ),
    );
  }
}
