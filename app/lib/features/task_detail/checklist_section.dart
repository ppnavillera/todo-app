import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/screen_strings.dart' as str;
import '../../core/rules/quick_add/returned_text.dart';
import '../../data/remote/remote.dart';
import '../../data/sync/typed_journal.dart';
import '../../platform/input_focus/input_focus.dart';
import '../common/labeled_text_field.dart';

/// 아직 저장하지 않은 체크리스트 글. 상세가 갖는다: 칸은 없어질 때 알려 주지 않고 해체 순서가 자식 먼저라, 치는 대로 여기에 둔다 (S18).
class ChecklistDrafts {
  ChecklistDrafts({this.add = '', this.journal, this.onAddCleared});

  /// 「항목 추가」 칸을 사용자가 비웠다: 적어 둔 글을 지운다.
  final void Function()? onAddCleared;

  /// 페이지가 닫혀도 남게 치는 대로 적는 곳 (Q176, 웹만).
  final TaskJournal? journal;

  /// 「항목 추가」 줄에 치던 글.
  String add;

  /// 더하지 못해 「항목 추가」 칸에 돌려놓은 글 (보낸 순서를 지키는 데 쓴다).
  final ReturnedText returned = ReturnedText();

  /// 닫는 길·가려짐·모드 전환이 치던 글을 꺼내 간 횟수. Enter 로 보낸 글이 끝날 때 그 칸 앞에 그대로 있는지 본다.
  int flushes = 0;

  void typeAdd(String text) {
    add = text;
    journal?.typeAdd(text);
    if (text.trim().isEmpty) {
      onAddCleared?.call();
    }
  }

  /// 칸이 있으면 등록해 둔다: 상세가 치던 새 항목 글을 꺼내거나 되돌릴 때 칸의 글도 맞춘다.
  void Function(String text)? showAdd;

  /// 칸이 있으면 등록해 둔다: [restore] 가 항목 칸의 글을 맞춘다.
  void Function(String id, String text)? showTitle;

  /// [add] 를 바꾸고 칸에도 보인다.
  void replaceAdd(String text) {
    add = text;
    showAdd?.call(text);
  }

  /// 칸에 마지막으로 넣었거나 저장한 제목. 저장 판단은 지금 행이 아니라 이 값과 견준다: 커서만 둔 사이 다른 기기가 바꾼 이름을
  /// 옛 이름으로 덮지 않는다.
  final Map<String, String> shown = {};
  final Map<String, ({String base, String text})> _titles = {};

  bool edited(String id) => _titles.containsKey(id);

  /// 저장하지 않은 고친 제목이 있는가. 비워 둔 칸(지우려는 것)은 세지 않는다.
  bool get hasTitles => _titles.values.any((d) => d.text.trim().isNotEmpty);

  void type(String id, String text) {
    final base = _titles[id]?.base ?? shown[id] ?? '';
    if (text == base) {
      _titles.remove(id);
    } else {
      _titles[id] = (base: base, text: text);
    }
    journal?.type(itemSlot(id), text, base: base);
  }

  /// 고친 제목을 꺼낸다: `text` 는 앞뒤 공백을 뗀 값(비었으면 지우는 것), `seen` 은 치기 시작할 때 칸이 보던 제목.
  /// 고치지 않았으면 null. 꺼낸 값이 새 기준이다.
  ({String text, String seen})? take(String id) {
    final draft = _titles.remove(id);
    if (draft == null) {
      return null;
    }
    final text = draft.text.trim();
    if (text == draft.base) {
      journal?.drop(itemSlot(id));
      return null;
    }
    journal?.submitted(itemSlot(id), text);
    shown[id] = text;
    return (text: text, seen: draft.base);
  }

  /// 고친 제목 모두. [blanks] 가 거짓이면 비운 칸은 꺼내지 않고 둔다.
  Map<String, ({String text, String seen})> takeAll({bool blanks = true}) => {
    for (final id in _titles.keys.toList())
      if (blanks || _titles[id]!.text.trim().isNotEmpty) id: ?take(id),
  };

  /// 저장하지 못한 고친 제목 [text] 를 되돌려 놓는다: 칸에 보이고, 벗어나거나 닫을 때 다시 저장한다. 그 사이 더 고쳤으면 그대로 둔다.
  void restore(String id, String text, String base) {
    if (!_titles.containsKey(id)) {
      _titles[id] = (base: base, text: text);
      shown[id] = base;
      showTitle?.call(id, text);
    }
  }

  /// 칸이 없어졌다. 치던 글은 상세가 먼저 꺼내 보관하고, 웹 기록은 그 저장·보관이 끝난 뒤에 지운다 (여기서 지우지 않는다).
  void release(String id) {
    _titles.remove(id);
    shown.remove(id);
  }
}

/// 체크리스트 항목 목록과 「항목 추가」 줄 (spec §5.4·§5.5, 4B-1 단계 4, ITEM-147·149).
///
/// - 줄마다 체크 상자(`{제목} 체크`·`{제목} 체크 해제`)와 제목 칸(`항목 제목`). 제목을 고치고 포커스를 벗어나거나 Enter 를 치면 저장하고,
///   비우고 벗어나면 삭제 표시한다 (H-i). 순서 끌기·손잡이는 없다. 칸이 없어지는 길(닫기·다른 할 일 등)은 상세가 [drafts] 에서 꺼내 저장한다.
/// - 줄 순서는 부모가 정해서 넘긴다 (체크한 항목은 아래로, `checklist_order.dart`). 이 위젯은 저장 순서를 모른다.
/// - 입력 칸은 모두 `LabeledTextField` 라 글을 치는 동안 접근성 구조가 바뀌지 않는다 (A16).
class ChecklistSection extends StatefulWidget {
  const ChecklistSection({
    super.key,
    required this.drafts,
    required this.items,
    required this.onToggle,
    required this.onRename,
    required this.onAdd,
    required this.formatter,
    this.inputAction = keepTypingInputAction,
  });

  /// 치던 글. 상세가 할 일마다 새로 만들고, 이 위젯의 `key` 도 할 일마다 다르다.
  final ChecklistDrafts drafts;

  /// 보일 순서대로의 항목 행.
  final List<JsonRow> items;
  final void Function(String id, bool checked) onToggle;
  final void Function(String id, String title, String seen) onRename;

  /// 항목 추가: 넣었거나 보관했으면 true (입력 칸을 비운다), 아니면 false. 넣지 못한 글을 [ChecklistDrafts] 에 돌려놓는
  /// 것은 받는 쪽이 한다: 그 사이 이 칸이 없어질 수 있다.
  final Future<bool> Function(String title) onAdd;
  final TextInputFormatter formatter;

  /// 「항목 추가」 칸의 자판 동작. 시험이 바꿔 끼우는 자리다(기본값 = 실제 구현).
  final TextInputAction Function() inputAction;

  @override
  State<ChecklistSection> createState() => _ChecklistSectionState();
}

class _ChecklistSectionState extends State<ChecklistSection> {
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, FocusNode> _focus = {};

  /// 마지막으로 본 행의 제목.
  final Map<String, String> _rowTitles = {};
  late final _add = TextEditingController(text: widget.drafts.add);
  final _addFocus = FocusNode();

  /// 더하기를 기다리는 「항목 추가」의 수.
  int _sending = 0;

  @override
  void initState() {
    super.initState();
    _register(widget.drafts);
    _sync();
  }

  void _register(ChecklistDrafts drafts) {
    drafts.showAdd = _showAdd;
    drafts.showTitle = _showTitle;
  }

  void _unregister(ChecklistDrafts drafts) {
    if (drafts.showAdd == _showAdd) {
      drafts.showAdd = null;
    }
    if (drafts.showTitle == _showTitle) {
      drafts.showTitle = null;
    }
  }

  static void _show(TextEditingController controller, String text) {
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _showAdd(String text) => _show(_add, text);

  void _showTitle(String id, String text) {
    if (_controllers[id] case final controller?) {
      _show(controller, text);
    }
  }

  @override
  void didUpdateWidget(ChecklistSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.drafts != widget.drafts) {
      _unregister(oldWidget.drafts);
      _register(widget.drafts);
    }
    _sync();
  }

  @override
  void dispose() {
    _unregister(widget.drafts);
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

  /// 항목마다 글 칸·포커스를 맞춘다 (없는 항목의 것은 정리). 고치고 있지 않은 칸은 행의 제목이 바뀌었거나 포커스가 없으면 행의 제목으로 맞춘다.
  void _sync() {
    final ids = {for (final item in widget.items) item['id']! as String};
    for (final id in _controllers.keys.toList()) {
      if (!ids.contains(id)) {
        _controllers.remove(id)!.dispose();
        _focus.remove(id)!.dispose();
        _rowTitles.remove(id);
        widget.drafts.release(id);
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
        widget.drafts.shown[id] = title;
      } else if (!widget.drafts.edited(id) &&
          (title != _rowTitles[id] || !(_focus[id]?.hasFocus ?? false))) {
        widget.drafts.shown[id] = title;
        if (controller.text != title) {
          _show(controller, title);
        }
      }
      _rowTitles[id] = title;
    }
  }

  /// 포커스를 벗어났거나 Enter: 바뀐 제목을 저장 (비면 삭제 표시). 행이 이미 사라졌으면 아무것도 하지 않는다.
  void _commit(String id) {
    if (!widget.items.any((i) => i['id'] == id)) {
      return;
    }
    final draft = widget.drafts.take(id);
    if (draft != null) {
      widget.onRename(id, draft.text, draft.seen);
    }
  }

  /// 「항목 추가」의 Enter. 보내는 순간 칸을 비워, 더하기를 기다리는 사이 친 글이 보낸 글과 섞이지 않게 한다.
  /// 더하지 못하면 받는 쪽이 칸이나 보관함에 돌려놓는다.
  Future<void> _submitAdd(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return;
    }
    final drafts = widget.drafts;
    drafts.returned.reset();
    drafts.replaceAdd(''); // 더하는 동안 상세가 닫혀도 두 번 더하지 않는다
    _sending++;
    try {
      await widget.onAdd(trimmed);
    } on Object {
      // 받는 쪽이 돌려놓지 못했다
      drafts.replaceAdd(drafts.returned.merge(text, drafts.add));
    } finally {
      _sending--;
    }
    // 계속 다음 항목을 입력할 수 있다. 그 사이 다른 글 칸을 눌렀으면 뺏지 않는다.
    final focused = FocusManager.instance.primaryFocus?.context;
    if (mounted &&
        focused?.findAncestorWidgetOfExactType<EditableText>() == null) {
      _addFocus.requestFocus();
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
              onChanged: (text) => widget.drafts.type(id, text),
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
              onChanged: widget.drafts.typeAdd,
              // 기본 동작은 Enter 에 칸의 포커스를 뺀다: 더하기를 기다리는 사이 친 글자가 갈 곳이 없어진다. 조합만 끝내고,
              // 더하는 중인 것이 없는 빈 칸의 Enter 만 자판을 내린다.
              onEditingComplete: () {
                _add.clearComposing();
                if (_sending == 0 && _add.text.trim().isEmpty) {
                  _addFocus.unfocus();
                }
              },
              onSubmitted: (text) => unawaited(_submitAdd(text)),
              inputFormatters: [
                FilteringTextInputFormatter.singleLineFormatter,
                widget.formatter,
              ],
              style: const TextStyle(fontSize: 17, color: Color(0xFF222222)),
              textInputAction: widget.inputAction(),
              maxLines: 1,
            ),
          ),
        ],
      ),
    );
  }
}
