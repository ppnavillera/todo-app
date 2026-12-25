/// 반복 프리셋 목록 — spec.md §5.9.3, 원본 캡처 `35`. 고른 값만 돌려주고 저장하지 않는다.
library;

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../app/screen_strings.dart' as str;
import '../../core/rules/recurrence/preset.dart';
import '../quick_date/date_layout.dart';
import 'repeat_strings.dart' as rs;

/// 고른 항목. 「취소」·바깥 누르기면 null (「없음」은 [Preset.none]). [start] 는 괄호 안 설명에 쓰는 시작일.
Future<Preset?> showRepeatPresetDialog(
  BuildContext context, {
  required DateTime start,
  required Preset checked,
  bool simpleList = false,
}) {
  final presets = presetList(simpleList: simpleList);
  // 구분선이 앞에 오는 항목 (캡처 `35`: 주중 묶음·휴일 묶음·사용자 설정).
  const firstOfGroup = {Preset.weekdays, Preset.weekend, Preset.custom};
  return showDialog<Preset>(
    context: context,
    builder: (dialogContext) => Dialog(
      backgroundColor: Colors.white,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: dateDialogWidth),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 20, 24, 8),
              child: Text(
                rs.presetTitle,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final preset in presets) ...[
                    if (firstOfGroup.contains(preset))
                      const Divider(height: 1, indent: 14, endIndent: 14),
                    _PresetRow(
                      preset: preset,
                      start: start,
                      checked: preset == checked,
                      onTap: () => Navigator.of(dialogContext).pop(preset),
                    ),
                  ],
                ],
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 4, 16, 12),
                child: TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text(str.dialogCancel),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _PresetRow extends StatelessWidget {
  const _PresetRow({
    required this.preset,
    required this.start,
    required this.checked,
    required this.onTap,
  });

  final Preset preset;
  final DateTime start;
  final bool checked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (name, detail) = rs.presetParts(preset, start);
    return Semantics(
      label: detail == null ? name : '$name $detail',
      button: true,
      checked: checked,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 13),
          child: Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    text: name,
                    style: TextStyle(
                      fontSize: 16,
                      color: checked ? appPrimaryColor : popupTextColor,
                    ),
                    children: [
                      if (detail != null)
                        TextSpan(
                          text: ' $detail',
                          style: const TextStyle(
                            fontSize: 14,
                            color: dateFaintColor,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (checked)
                const Icon(Icons.check, color: appPrimaryColor, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
