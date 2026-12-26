import 'package:flutter/material.dart';

import '../../app/screen_strings.dart' as str;
import '../../app/unsaved_texts.dart';
import '../../data/local/local_store.dart';
import '../../data/remote/remote.dart';
import '../../data/sync/sync_engine.dart';
import '../menu/new_item_dialogs.dart';

/// 목록 편집의 「폴더」 줄을 눌렀을 때 고르는 창 (ITEM-128, 4A-2 계약 단계 1): 「폴더 없음」, 있는 폴더들, 「폴더 추가」.
/// 폴더 안에 폴더는 없으므로(00 §2.2) 여기에는 폴더를 고르는 길 말고 목록의 소속만 있다.
/// 돌려주는 값: 고른 폴더 ID(없음 = `null` 값을 담은 결과), 창을 그냥 닫으면 null(결과 없음).
Future<FolderPick?> showFolderPicker(
  BuildContext context, {
  required SyncEngine engine,
  required LocalStore store,
  required String? selectedId,
  DraftSlot? nameDraft,
}) {
  return showDialog<FolderPick>(
    context: context,
    builder: (_) => _FolderPicker(
      engine: engine,
      store: store,
      selectedId: selectedId,
      nameDraft: nameDraft,
    ),
  );
}

/// 고른 폴더. [id] 가 null 이면 「폴더 없음」.
class FolderPick {
  const FolderPick(this.id);

  final String? id;
}

class _FolderPicker extends StatelessWidget {
  const _FolderPicker({
    required this.engine,
    required this.store,
    required this.selectedId,
    required this.nameDraft,
  });

  final SyncEngine engine;
  final LocalStore store;
  final String? selectedId;

  /// 「폴더 추가」 창의 이름 (세션이 끊길 때 맡긴다).
  final DraftSlot? nameDraft;

  Future<void> _add(BuildContext context) async {
    final name = await showNameDialog(
      context,
      title: str.folderAddTitle,
      draft: nameDraft,
    );
    if (name == null || name.trim().isEmpty || !context.mounted) {
      return;
    }
    final id = await engine.createListGroup(name);
    if (context.mounted) {
      Navigator.of(context).pop(FolderPick(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<JsonRow>>(
      stream: store.watchRows('list_groups'),
      builder: (context, snapshot) {
        final groups = [...(snapshot.data ?? const <JsonRow>[])]
          ..sort((a, b) {
            final byOrder = ((a['sort_order'] as num?) ?? 0).compareTo(
              (b['sort_order'] as num?) ?? 0,
            );
            return byOrder != 0
                ? byOrder
                : '${a['created_at']}'.compareTo('${b['created_at']}');
          });
        return SimpleDialog(
          title: const Text(str.folderPickTitle),
          children: [
            _option(
              context,
              label: str.a11yFolderNone,
              text: str.folderNoneText,
              selected: selectedId == null,
              onTap: () => Navigator.of(context).pop(const FolderPick(null)),
            ),
            for (final g in groups)
              _option(
                context,
                label: str.a11yFolderRow('${g['name']}'),
                text: '${g['name']}',
                selected: selectedId == g['id'],
                onTap: () =>
                    Navigator.of(context).pop(FolderPick(g['id'] as String)),
              ),
            _option(
              context,
              label: str.a11yFolderAdd,
              text: str.folderAddText,
              selected: false,
              onTap: () => _add(context),
              icon: Icons.add,
            ),
          ],
        );
      },
    );
  }

  Widget _option(
    BuildContext context, {
    required String label,
    required String text,
    required bool selected,
    required VoidCallback onTap,
    IconData? icon,
  }) {
    return Semantics(
      label: label,
      button: true,
      selected: selected,
      onTap: onTap,
      excludeSemantics: true,
      child: SimpleDialogOption(
        onPressed: onTap,
        child: Row(
          children: [
            Icon(
              icon ??
                  (selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked),
              size: 22,
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(text)),
          ],
        ),
      ),
    );
  }
}
