import 'package:flutter/material.dart';

import '../../app/screen_strings.dart' as str;
import '../../core/rules/list_rules/list_rules.dart';
import '../../data/local/local_store.dart';
import '../../data/remote/remote.dart';
import '../common/labeled_text_field.dart';

/// 「이동」 창 (spec §5.11.11 [확인], 4B-1 계약 ITEM-152, 캡처 `18`): 검색 · 기본함 · 일반 목록 · 폴더 아래 목록.
/// 지금 목록은 ✓ 로 보이고 고를 수 없다. 보관(닫힌) 목록은 나오지 않는다. 고른 목록의 ID 를 돌려준다 (닫으면 null).
Future<String?> showMoveDialog(
  BuildContext context, {
  required LocalStore store,
  required String? currentListId,
}) => showDialog<String>(
  context: context,
  builder: (_) => _MoveDialog(store: store, currentListId: currentListId),
);

class _MoveDialog extends StatefulWidget {
  const _MoveDialog({required this.store, required this.currentListId});

  final LocalStore store;
  final String? currentListId;

  @override
  State<_MoveDialog> createState() => _MoveDialogState();
}

class _MoveDialogState extends State<_MoveDialog> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  static int _byOrder(JsonRow a, JsonRow b) {
    final byOrder = ((a['sort_order'] as num?) ?? 0).compareTo(
      (b['sort_order'] as num?) ?? 0,
    );
    return byOrder != 0
        ? byOrder
        : '${a['created_at']}'.compareTo('${b['created_at']}');
  }

  String _nameOf(JsonRow list) =>
      list['is_inbox'] == true ? str.inboxTitle : '${list['name'] ?? ''}';

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420, maxHeight: 560),
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          label: str.moveTitle,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        str.moveTitle,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Semantics(
                      label: str.a11yMoveClose,
                      button: true,
                      onTap: () => Navigator.of(context).pop(),
                      excludeSemantics: true,
                      child: IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: Row(
                  children: [
                    const ExcludeSemantics(
                      child: Icon(Icons.search, color: Color(0xFFABADAD)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: LabeledTextField(
                        label: str.a11yMoveSearch,
                        hint: str.moveSearchHint,
                        controller: _search,
                        onChanged: (_) => setState(() {}),
                        style: const TextStyle(fontSize: 16),
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(child: _lists(context)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _lists(BuildContext context) {
    return StreamBuilder<List<JsonRow>>(
      stream: widget.store.watchRows('lists'),
      builder: (context, listsSnapshot) {
        return StreamBuilder<List<JsonRow>>(
          stream: widget.store.watchRows('list_groups'),
          builder: (context, groupsSnapshot) {
            final lists = <JsonRow>[
              for (final row in listsSnapshot.data ?? const <JsonRow>[])
                if (row['deleted_at'] == null) row,
            ];
            final groups = [
              for (final row in groupsSnapshot.data ?? const <JsonRow>[])
                if (row['deleted_at'] == null) row,
            ]..sort(_byOrder);
            final byKey = {for (final g in groups) g['id']: g};
            final choices = visibleMoveChoices([
              for (final list in lists)
                MoveChoice(
                  id: list['id']! as String,
                  name: _nameOf(list),
                  isClosed: list['is_closed'] == true,
                ),
            ]);
            final open = {for (final c in choices) c.id};
            final query = _search.text.trim().toLowerCase();
            bool matches(JsonRow list) =>
                query.isEmpty || _nameOf(list).toLowerCase().contains(query);
            final visible = [
              for (final list in lists)
                if (open.contains(list['id']) && matches(list)) list,
            ]..sort(_byOrder);
            final inbox = [
              for (final l in visible)
                if (l['is_inbox'] == true) l,
            ];
            final loose = [
              for (final l in visible)
                if (l['is_inbox'] != true &&
                    (l['group_id'] == null ||
                        !byKey.containsKey(l['group_id'])))
                  l,
            ];
            return ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.only(bottom: 12),
              children: [
                for (final l in inbox) _row(context, l),
                for (final l in loose) _row(context, l),
                for (final g in groups)
                  ..._folder(context, g, [
                    for (final l in visible)
                      if (l['group_id'] == g['id']) l,
                  ]),
              ],
            );
          },
        );
      },
    );
  }

  List<Widget> _folder(
    BuildContext context,
    JsonRow group,
    List<JsonRow> rows,
  ) {
    if (rows.isEmpty) {
      return const [];
    }
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
        child: Text(
          '${group['name'] ?? ''}',
          style: const TextStyle(fontSize: 14, color: Color(0xFF8B8D96)),
        ),
      ),
      for (final l in rows) _row(context, l),
    ];
  }

  Widget _row(BuildContext context, JsonRow list) {
    final id = list['id']! as String;
    final name = _nameOf(list);
    final current = !canMoveTo(
      currentListId: widget.currentListId,
      targetId: id,
    );
    void pick() => Navigator.of(context).pop(id);
    return Semantics(
      label: str.a11yMoveChoice(name),
      button: true,
      enabled: !current,
      selected: current,
      onTap: current ? null : pick,
      excludeSemantics: true,
      child: InkWell(
        onTap: current ? null : pick,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    color: current
                        ? const Color(0xFF8B8D96)
                        : const Color(0xFF222222),
                  ),
                ),
              ),
              if (current) const Icon(Icons.check, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
