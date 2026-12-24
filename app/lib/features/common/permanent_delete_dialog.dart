/// 「영구 삭제」 확인 창 (spec §5.11.8, 문구 Q7). 서버에 저장된 적 없는 할 일은 휴지통이 없어 지우면 바로 사라진다 (00 §8.3).
/// 6단계의 스와이프·선택·상세 삭제와 휴지통 영구 삭제도 이 창을 쓴다.
library;

import 'package:flutter/material.dart';

import '../../app/screen_strings.dart' as str;
import '../../data/sync/sync_engine.dart';

/// 확인이면 true. 취소·바깥 누르기·뒤로는 false.
Future<bool> confirmPermanentDelete(
  BuildContext context,
  PermanentDelete target,
) async {
  final body = target.count > 1
      ? str.permanentDeleteManyBody(target.count)
      : target.note
      ? str.permanentDeleteNoteBody
      : str.permanentDeleteTaskBody;
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final colors = Theme.of(dialogContext).colorScheme;
      return AlertDialog(
        title: const Text(str.permanentDeleteTitle),
        content: Text(body),
        actions: [
          Semantics(
            label: str.a11yCancel,
            button: true,
            onTap: () => Navigator.of(dialogContext).pop(false),
            excludeSemantics: true,
            child: TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text(str.dialogCancel),
            ),
          ),
          Semantics(
            label: str.a11yConfirm,
            button: true,
            onTap: () => Navigator.of(dialogContext).pop(true),
            excludeSemantics: true,
            child: FilledButton(
              // §5.11.8: 확인 단추는 빨간색 [확인].
              style: FilledButton.styleFrom(
                backgroundColor: colors.error,
                foregroundColor: colors.onError,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text(str.confirmButton),
            ),
          ),
        ],
      );
    },
  );
  return result ?? false;
}
