import 'package:flutter/material.dart';

import '../../app/screen_strings.dart' as str;
import '../../data/sync/sync_engine.dart';

/// 목록 보관·삭제의 확인 창과 실행 (spec §5.11.12, 4A-2 계약 ITEM-126·127). 메뉴 길게 누르기와 목록 편집의 ⋮ 가 같이 쓴다.
/// 보관 확인 창의 설명은 spec §5.11.12 의 원본 문구 그대로다.
Future<bool> confirmArchiveList(BuildContext context, SyncEngine engine, String listId) async {
  final ok = await _confirm(context, title: str.archiveConfirmTitle, guide: str.archiveConfirmGuide);
  if (!ok) {
    return false;
  }
  await engine.archiveList(listId);
  return true;
}

Future<bool> confirmDeleteList(BuildContext context, SyncEngine engine, String listId, String name) async {
  final ok = await _confirm(context, title: str.deleteListConfirmTitle(name), guide: str.deleteListConfirmGuide);
  if (!ok) {
    return false;
  }
  await engine.deleteList(listId);
  return true;
}

Future<bool> confirmDeleteFolder(BuildContext context, SyncEngine engine, String id, String name) async {
  final ok = await _confirm(context, title: str.deleteFolderConfirmTitle(name), guide: str.deleteFolderConfirmGuide);
  if (!ok) {
    return false;
  }
  await engine.deleteListGroup(id);
  return true;
}

Future<bool> confirmDeleteTag(BuildContext context, SyncEngine engine, String name) async {
  final ok = await _confirm(context, title: str.deleteTagConfirmTitle(name), guide: str.deleteTagConfirmGuide);
  if (!ok) {
    return false;
  }
  await engine.deleteTag(name);
  return true;
}

Future<bool> _confirm(BuildContext context, {required String title, required String guide}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(guide),
      actions: [
        Semantics(
          label: str.a11yCancel,
          button: true,
          onTap: () => Navigator.of(dialogContext).pop(false),
          excludeSemantics: true,
          child: TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text(str.dialogCancel)),
        ),
        Semantics(
          label: str.a11yConfirm,
          button: true,
          onTap: () => Navigator.of(dialogContext).pop(true),
          excludeSemantics: true,
          child: FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text(str.confirmButton)),
        ),
      ],
    ),
  );
  return result ?? false;
}
