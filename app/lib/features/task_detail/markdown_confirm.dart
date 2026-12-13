import 'package:flutter/material.dart';

import '../../app/screen_strings.dart' as str;

/// 텍스트 → 체크리스트 변환 전 마크다운 확인 대화상자 (spec §5.4 [확인: 보조 도구(apktool)], 4B-1 A18).
/// 제목·본문·버튼 글자는 원본 그대로다. 「계속」이면 true, 「취소」·바깥을 눌러 닫기면 false. 「다시 묻지 않기」는 없다 (정책 `markdownConfirmDontAskAgain`).
Future<bool> showMarkdownConfirm(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text(str.markdownConfirmTitle),
      content: const Text(str.markdownConfirmBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text(str.markdownConfirmCancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text(str.markdownConfirmContinue),
        ),
      ],
    ),
  );
  return result ?? false;
}
