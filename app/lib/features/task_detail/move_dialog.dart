import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../app/layout.dart';
import '../../app/screen_strings.dart' as str;
import '../../core/rules/list_rules/list_rules.dart';
import '../../data/local/local_store.dart';
import '../../data/remote/remote.dart';
import '../common/labeled_text_field.dart';

/// 「이동」 창 (spec §5.11.11 [확인], 4B-1 계약 ITEM-152, 캡처 `18`): 아래 시트. 왼쪽 ×·검색 칸·흰 카드(기본함 · 일반 목록 ·
/// 폴더 줄과 그 아래 들여쓴 목록). 지금 목록은 파란 ✓ 로 보이고 고를 수 없다. 보관(닫힌) 목록은 나오지 않는다.
/// 고른 목록의 ID 를 돌려준다 (닫으면 null).
Future<String?> showMoveDialog(
  BuildContext context, {
  required LocalStore store,
  required String? currentListId,
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  barrierColor: popupScrimColor,
  constraints: const BoxConstraints(maxWidth: popupSheetMaxWidth),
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
    final media = MediaQuery.of(context);
    // 자판이 뜨면 그만큼 위로 올리고, 남는 자리를 넘지 않게 줄인다.
    final height = math.min(
      media.size.height * popupMoveSheetHeightFraction,
      media.size.height - media.viewInsets.bottom,
    );
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: Container(
        key: const Key('move-sheet'),
        height: height,
        decoration: const BoxDecoration(
          color: popupSheetBackground,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(popupSheetTopRadius),
          ),
        ),
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          label: str.moveTitle,
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 12, 16, 4),
                  child: Row(
                    children: [
                      Semantics(
                        label: str.a11yMoveClose,
                        button: true,
                        onTap: () => Navigator.of(context).pop(),
                        excludeSemantics: true,
                        child: IconButton(
                          icon: const Icon(Icons.close, color: popupTextColor),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          str.moveTitle,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: popupTextColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  key: const Key('move-search-box'),
                  margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: popupFieldBackground,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: LabeledTextField(
                    label: str.a11yMoveSearch,
                    hint: str.moveSearchHint,
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
                Expanded(child: _lists(context)),
              ],
            ),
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
            final rows = [
              for (final l in inbox) _row(context, l),
              for (final l in loose) _row(context, l),
              for (final g in groups)
                ..._folder(context, g, [
                  for (final l in visible)
                    if (l['group_id'] == g['id']) l,
                ]),
            ];
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              child: rows.isEmpty
                  ? const SizedBox.shrink()
                  : Container(
                      key: const Key('move-card'),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(popupCardRadius),
                      ),
                      child: Material(
                        type: MaterialType.transparency,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: rows,
                        ),
                      ),
                    ),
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
      // 폴더 줄은 이름만 보인다 (접기는 없다: 누르는 것이 아니다).
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            const ExcludeSemantics(
              child: Icon(Icons.folder_outlined, color: popupIconColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '${group['name'] ?? ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 16, color: popupTextColor),
              ),
            ),
          ],
        ),
      ),
      for (final l in rows) _row(context, l, indented: true),
    ];
  }

  Widget _row(BuildContext context, JsonRow list, {bool indented = false}) {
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
          padding: EdgeInsets.fromLTRB(indented ? 40 : 16, 12, 16, 12),
          child: Row(
            children: [
              Icon(
                list['is_inbox'] == true ? Icons.inbox_outlined : Icons.menu,
                color: popupIconColor,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 16, color: popupTextColor),
                ),
              ),
              if (current)
                const Icon(Icons.check, size: 20, color: appPrimaryColor),
            ],
          ),
        ),
      ),
    );
  }
}
