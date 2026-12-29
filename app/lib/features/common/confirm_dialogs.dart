/// 휴지통 비우기·영구 삭제·선택 삭제·첨부 삭제의 확인 창 (`6-14`·`6-14a`·`26`).
/// 모두 취소·바깥 누르기·뒤로는 false. 빨간 글자는 영구 삭제의 「삭제」만 (§5.11.8, `6-14a`).
library;

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../closed_lists/closed_strings.dart' as cs;

/// `6-14a` 에서 읽은 영구 삭제 「삭제」의 빨강.
const Color _destructiveColor = Color(0xFFF2262E);

/// §5.11.8 「휴지통 비우기」 (`6-14`).
Future<bool> confirmEmptyTrash(BuildContext context) => _confirm(
  context,
  title: cs.emptyTrashTitle,
  body: cs.emptyTrashBody,
  confirmText: cs.okButton,
);

/// §5.11.8 영구 삭제. [count] 가 1이면 노트·할 일의 글이 다르고, 여럿이면 개수 글 (`6-14a`, 결B2).
Future<bool> confirmPurge(
  BuildContext context, {
  required int count,
  required bool note,
}) => _confirm(
  context,
  title: cs.purgeTitle,
  body: count > 1
      ? cs.purgeManyBody(count)
      : note
      ? cs.purgeNoteBody
      : cs.purgeTaskBody,
  confirmText: cs.deleteButton,
  destructive: true,
);

/// §5.11.7 선택 삭제가 50개 이상일 때 (판정은 `needsDeleteConfirm`).
Future<bool> confirmBulkDelete(BuildContext context, {required int count}) =>
    _confirm(
      context,
      title: cs.bulkDeleteTitle,
      body: cs.bulkDeleteBody(count),
      confirmText: cs.okButton,
    );

/// §5.8 첨부 하나 삭제 (`26`).
Future<bool> confirmAttachmentDelete(BuildContext context) => _confirm(
  context,
  title: cs.attachmentDeleteTitle,
  body: cs.attachmentDeleteBody,
  confirmText: cs.deleteButton,
);

Future<bool> _confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String confirmText,
  bool destructive = false,
}) async {
  const buttonStyle = TextStyle(fontSize: 16, fontWeight: FontWeight.w700);
  final result = await showDialog<bool>(
    context: context,
    barrierColor: popupScrimColor,
    builder: (dialog) => AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 40),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      // 여백은 `6-14`·`6-14a` 의 창 높이(약 173dp)에 맞춘 값. 단추의 눌리는 높이 48 은 그대로다.
      titlePadding: const EdgeInsets.fromLTRB(24, 21, 24, 0),
      contentPadding: const EdgeInsets.fromLTRB(24, 8, 24, 5),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 15, 10),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: popupTextColor,
        ),
      ),
      content: Text(
        body,
        style: const TextStyle(
          fontSize: 16,
          // `6-14` 의 줄 간격 73px(27.8dp).
          height: 1.74,
          color: popupTextColor,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialog).pop(false),
          child: const Text(cs.cancelButton, style: buttonStyle),
        ),
        TextButton(
          style: destructive
              ? TextButton.styleFrom(foregroundColor: _destructiveColor)
              : null,
          onPressed: () => Navigator.of(dialog).pop(true),
          child: Text(confirmText, style: buttonStyle),
        ),
      ],
    ),
  );
  return result ?? false;
}
