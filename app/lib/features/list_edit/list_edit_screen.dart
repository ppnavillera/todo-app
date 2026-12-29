import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../app/layout.dart';
import '../../app/screen_strings.dart' as str;
import '../../app/unsaved_texts.dart';
import '../../core/rules/policies/policies.dart';
import '../../data/local/local_store.dart';
import '../../data/remote/remote.dart';
import '../../data/sync/sync_engine.dart';
import '../common/name_text_field.dart';
import 'folder_picker.dart';
import 'list_actions.dart';
import 'smart_mode.dart';

/// 목록 추가·편집 화면을 연다 (spec §5.11.12, 캡처 `20-list-new`·`21-list-edit`·`21b-list-smart-option`, 4A-2 계약 단계 1).
/// 폭 600 미만은 전체 화면, 600 이상은 가운데 큰 창이다. [listId] 가 없으면 새 목록(「목록 추가」), 있으면 편집(「목록 편집」).
Future<void> showListEditor(
  BuildContext context, {
  required SyncEngine engine,
  required LocalStore store,
  String? listId,
  DraftSlot Function(String key)? draftOf,
  void Function(Future<String> id)? onCreated,
}) {
  final screen = ListEditScreen(
    engine: engine,
    store: store,
    listId: listId,
    draftOf: draftOf,
    onCreated: onCreated,
  );
  if (MediaQuery.sizeOf(context).width >= wideLayoutMinWidth) {
    return showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520, maxHeight: 640),
          child: screen,
        ),
      ),
    );
  }
  return Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => screen, fullscreenDialog: true),
  );
}

/// 목록 추가·편집 화면 본문. 「보기 유형」·「새로운 멤버 초대하기」·「목록 유형」·무지개(사용자 색)는 이 앱에 없다 (막다른 단추 없음).
class ListEditScreen extends StatefulWidget {
  const ListEditScreen({
    super.key,
    required this.engine,
    required this.store,
    this.listId,
    this.draftOf,
    this.onCreated,
  });

  /// 새 목록을 저장했다: 로컬에 넣고 나면 그 ID 를 준다 (「이동」 창의 「+ 목록 추가」).
  final void Function(Future<String> id)? onCreated;

  final SyncEngine engine;
  final LocalStore store;
  final String? listId;

  /// 세션이 끊길 때 이름 칸의 글(과 「폴더 추가」 창의 글)을 맡기는 곳.
  final DraftSlot Function(String key)? draftOf;

  @override
  State<ListEditScreen> createState() => _ListEditScreenState();
}

class _ListEditScreenState extends State<ListEditScreen> {
  final _name = TextEditingController();
  String? _color;
  String? _groupId;
  int _smartMode = 1;
  bool _expanded = false;
  bool _loaded = false;

  /// 화면이 맞춰 둔 저장된 값. 안 바꾼 칸은 다른 곳의 새 값을 따라가고, 저장은 이것과 다른 칸만 보낸다 (Q210).
  String _initialName = '';
  String? _initialColor;
  String? _initialGroupId;
  int _initialSmartMode = 1;
  StreamSubscription<Object?>? _rows;

  bool get _isEdit => widget.listId != null;

  late final DraftSlot? _draft = widget.draftOf?.call(
    widget.listId == null ? 'list-add' : 'list-edit:${widget.listId}',
  );

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
    _expanded =
        _isEdit; // 편집 화면은 「폴더」·「스마트 목록에 표시」 줄이 처음부터 펼쳐져 있다 (`21-list-edit`).
    if (!_isEdit) {
      _name.text = _draft?.take() ?? '';
    }
    unawaited(_load());
  }

  Future<void> _load() async {
    final id = widget.listId;
    if (id != null) {
      final row = await widget.store.getRow('lists', id);
      if (row != null && mounted) {
        _take(row);
        final kept = _draft?.take();
        if (kept != null) {
          _name.text = kept;
        }
        _rows = widget.store.watchRows('lists').listen((rows) {
          final next = rows.where((r) => r['id'] == id).firstOrNull;
          if (next != null && mounted) {
            setState(() => _take(next));
          }
        });
      }
    }
    if (mounted) {
      setState(() => _loaded = true);
    }
  }

  /// [row] 의 값을 **바꾸지 않은 칸**에만 넣는다.
  void _take(JsonRow row) {
    if (_name.text == _initialName) {
      _initialName = (row['name'] as String?) ?? '';
      if (_name.text != _initialName) {
        _name.text = _initialName;
      }
    }
    if (_color == _initialColor) {
      _color = _initialColor = row['color'] as String?;
    }
    if (_groupId == _initialGroupId) {
      _groupId = _initialGroupId = row['group_id'] as String?;
    }
    if (_smartMode == _initialSmartMode) {
      _smartMode = _initialSmartMode =
          (row['smart_list_mode'] as num?)?.toInt() ?? 1;
    }
  }

  @override
  void dispose() {
    if (_draft case final draft? when draft.ending) {
      draft.keep(_name.text, initial: _initialName);
    }
    unawaited(_rows?.cancel());
    _name.dispose();
    super.dispose();
  }

  bool get _canSave => _loaded && _name.text.trim().isNotEmpty;

  Future<void> _save() async {
    if (!_canSave) {
      return;
    }
    final name = _name.text.trim();
    final navigator = Navigator.of(context);
    final id = widget.listId;
    // 로컬에 먼저 쓰고 바로 닫는다 (낙관적). 서버가 한도로 거절하면 나중에 줄이 사라지고 안내가 뜬다.
    if (id == null) {
      final created = widget.engine.createListWith(
        name: name,
        color: _color,
        groupId: _groupId,
        smartListMode: _smartMode,
      );
      widget.onCreated?.call(created);
      unawaited(created);
    } else {
      unawaited(
        widget.engine.updateRow('lists', id, {
          if (_name.text != _initialName) 'name': name,
          if (_color != _initialColor) 'color': _color,
          if (_groupId != _initialGroupId) 'group_id': _groupId,
          if (_smartMode != _initialSmartMode) 'smart_list_mode': _smartMode,
        }),
      );
    }
    navigator.pop();
  }

  Future<void> _pickFolder() async {
    final pick = await showFolderPicker(
      context,
      engine: widget.engine,
      store: widget.store,
      selectedId: _groupId,
      nameDraft: widget.draftOf?.call('folder-add'),
    );
    if (pick != null && mounted) {
      setState(() => _groupId = pick.id);
    }
  }

  Future<void> _pickSmart() async {
    final pick = await showDialog<SmartChoice>(
      context: context,
      barrierColor: sortPanelScrimColor,
      builder: (_) => _SmartOptionDialog(current: smartChoiceOf(_smartMode)),
    );
    if (pick != null && mounted) {
      setState(() => _smartMode = smartModeAfterPick(pick, _smartMode));
    }
  }

  Future<void> _archive() async {
    final id = widget.listId!;
    final navigator = Navigator.of(context);
    if (await confirmArchiveList(context, widget.engine, id) && mounted) {
      navigator.pop();
    }
  }

  Future<void> _delete() async {
    final id = widget.listId!;
    final navigator = Navigator.of(context);
    if (await confirmDeleteList(context, widget.engine, id, _initialName) &&
        mounted) {
      navigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: appPageBackground,
      body: SafeArea(
        child: Semantics(
          label: _isEdit ? str.listEditTitle : str.listAddTitle,
          container: true,
          explicitChildNodes: true,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              _header(),
              const SizedBox(height: 12),
              NameTextField(
                controller: _name,
                autofocus: !_isEdit,
                onSubmitted: () => unawaited(_save()),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: const Color(0xFFEBECF2),
                  prefixIcon: const Icon(Icons.menu, color: Color(0xFFBDBDBD)),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              _colorCard(),
              const SizedBox(height: 16),
              if (!_expanded)
                Center(
                  child: Semantics(
                    label: str.listMoreToggle,
                    button: true,
                    onTap: () => setState(() => _expanded = true),
                    excludeSemantics: true,
                    child: TextButton.icon(
                      onPressed: () => setState(() => _expanded = true),
                      icon: const Text(str.listMoreToggle),
                      label: const Icon(Icons.expand_more),
                    ),
                  ),
                )
              else
                _moreCard(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return SizedBox(
      height: 56,
      child: Row(
        children: [
          Semantics(
            label: str.a11yClose,
            button: true,
            onTap: () => Navigator.of(context).pop(),
            excludeSemantics: true,
            child: IconButton(
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _isEdit ? str.listEditTitle : str.listAddTitle,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
          ),
          Semantics(
            label: str.a11yListSave,
            button: true,
            enabled: _canSave,
            onTap: _canSave ? () => unawaited(_save()) : null,
            excludeSemantics: true,
            child: IconButton(
              icon: const Icon(Icons.check),
              onPressed: _canSave ? () => unawaited(_save()) : null,
            ),
          ),
          if (_isEdit)
            Semantics(
              label: str.a11yListOptions,
              button: true,
              excludeSemantics: true,
              child: PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert),
                onSelected: (value) =>
                    unawaited(value == 'archive' ? _archive() : _delete()),
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'archive',
                    child: Text(str.menuItemArchive),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(str.menuItemDelete),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _card({required Widget child}) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Padding(padding: const EdgeInsets.all(16), child: child),
  );

  Widget _colorCard() {
    final choices = <({String name, String? hex})>[
      (name: str.listColorNone, hex: null),
      for (final e in listColorChoices.entries) (name: e.key, hex: e.value),
    ];
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(str.listColorTitle, style: TextStyle(fontSize: 16)),
          const SizedBox(height: 14),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final c in choices)
                _ColorChip(
                  name: c.name,
                  hex: c.hex,
                  selected:
                      (c.hex == null && _color == null) ||
                      (c.hex != null &&
                          _color?.toLowerCase() == c.hex!.toLowerCase()),
                  onTap: () => setState(() => _color = c.hex),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _moreCard() {
    return StreamBuilder<List<JsonRow>>(
      stream: widget.store.watchRows('list_groups'),
      builder: (context, snapshot) {
        String? folderName;
        for (final g in snapshot.data ?? const <JsonRow>[]) {
          if (g['id'] == _groupId) {
            folderName = g['name'] as String?;
          }
        }
        return _card(
          child: Column(
            children: [
              _valueRow(
                label: str.a11yFolderPick,
                title: str.listFolderRow,
                value: folderName ?? str.folderNoneText,
                onTap: _pickFolder,
              ),
              const Divider(height: 1),
              _valueRow(
                label: str.a11ySmartListRow,
                title: str.listSmartRow,
                value: smartChoiceOf(_smartMode) == SmartChoice.hidden
                    ? str.smartOptionHidden
                    : str.smartOptionAllTasks,
                onTap: _pickSmart,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _valueRow({
    required String label,
    required String title,
    required String value,
    required VoidCallback onTap,
  }) {
    return Semantics(
      label: label,
      value: value,
      button: true,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Row(
            children: [
              Expanded(
                child: Text(title, style: const TextStyle(fontSize: 16)),
              ),
              Text(
                value,
                style: const TextStyle(fontSize: 16, color: Color(0xFF9E9E9E)),
              ),
              const Icon(Icons.chevron_right, color: Color(0xFF9E9E9E)),
            ],
          ),
        ),
      ),
    );
  }
}

class _ColorChip extends StatelessWidget {
  const _ColorChip({
    required this.name,
    required this.hex,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final String? hex;
  final bool selected;
  final VoidCallback onTap;

  static Color _parse(String hex) =>
      Color(0xFF000000 | int.parse(hex.substring(1), radix: 16));

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: str.a11yColorChip(name),
      button: true,
      selected: selected,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 38,
          height: 38,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? appPrimaryColor : Colors.transparent,
              width: 2,
            ),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: hex == null ? Colors.white : _parse(hex!),
              border: hex == null
                  ? Border.all(color: const Color(0xFFDDDDDD))
                  : null,
            ),
            child: hex == null
                ? const Icon(Icons.block, size: 22, color: Color(0xFFFF6161))
                : null,
          ),
        ),
      ),
    );
  }
}

/// 「스마트 목록에 표시」 창 (캡처 `21b`): 제목, 설명(큰따옴표), 라디오 「모든 작업」·「표시하지 않음」, 「취소」.
class _SmartOptionDialog extends StatelessWidget {
  const _SmartOptionDialog({required this.current});

  final SmartChoice current;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(str.smartOptionTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            str.smartOptionGuide,
            style: TextStyle(color: Color(0xFF757575)),
          ),
          const SizedBox(height: 12),
          _radio(
            context,
            SmartChoice.allTasks,
            str.a11yAllTasks,
            str.smartOptionAllTasks,
          ),
          _radio(
            context,
            SmartChoice.hidden,
            str.a11yHideTasks,
            str.smartOptionHidden,
          ),
        ],
      ),
      actions: [
        Semantics(
          label: str.a11yCancel,
          button: true,
          onTap: () => Navigator.of(context).pop(),
          excludeSemantics: true,
          child: TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(str.dialogCancel),
          ),
        ),
      ],
    );
  }

  Widget _radio(
    BuildContext context,
    SmartChoice value,
    String label,
    String text,
  ) {
    final selected = current == value;
    return Semantics(
      label: label,
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      onTap: () => Navigator.of(context).pop(value),
      excludeSemantics: true,
      child: InkWell(
        onTap: () => Navigator.of(context).pop(value),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color: selected ? appPrimaryColor : const Color(0xFFBDBDBD),
              ),
              const SizedBox(width: 12),
              Text(text, style: const TextStyle(fontSize: 16)),
            ],
          ),
        ),
      ),
    );
  }
}
