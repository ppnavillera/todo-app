/// 12시간제 한국어 시각 창 (§4.5, 원본 캡처 `33`). 앱 전체의 언어 설정을 바꾸지 않고 이 창에만 적용한다.
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'date_strings.dart' as ds;

/// 고른 시각(0시부터의 분). 취소면 null.
Future<int?> pickTimeOfDay(
  BuildContext context, {
  required int initialMinute,
}) async {
  final picked = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(
      hour: initialMinute ~/ 60,
      minute: initialMinute % 60,
    ),
    helpText: ds.timeRow,
    builder: (dialogContext, child) => Localizations.override(
      context: dialogContext,
      locale: const Locale('ko'),
      delegates: GlobalMaterialLocalizations.delegates,
      child: MediaQuery(
        data: MediaQuery.of(
          dialogContext,
        ).copyWith(alwaysUse24HourFormat: false),
        child: child!,
      ),
    ),
  );
  return picked == null ? null : picked.hour * 60 + picked.minute;
}
