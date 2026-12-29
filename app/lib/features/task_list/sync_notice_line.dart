import 'package:flutter/material.dart';

import '../../app/screen_strings.dart' as str;
import '../../data/local/local_store.dart';
import '../../data/sync/sync_notice.dart';
import 'rejection_text.dart';

/// 엔진 안내 한 줄 (접근성 이름 `동기화 안내`). 「다른 기기에서 바뀜」은 00 §8.3 따옴표 문구 그대로, 「저장 못 함」은 서버 거절 코드가 있으면
/// 문구 표(Q6·Q7, `core/errors/error_messages.dart`)의 글자, 없으면 Q61 임시 문구다.
///
/// 목록 화면과, 그 화면을 가리는 상세·달력 시트가 같이 쓴다 (5A 계약 A20b).
class SyncNoticeLine extends StatelessWidget {
  const SyncNoticeLine({super.key, required this.notice, required this.store});

  final SyncNotice notice;
  final LocalStore store;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      key: ValueKey(notice),
      future: switch (notice.kind) {
        SyncNoticeKind.changedElsewhere => Future.value('다른 기기에서 바뀜'),
        SyncNoticeKind.movedToInbox => Future.value(str.movedToInboxNotice),
        SyncNoticeKind.taskGone => Future.value(str.taskDeletedSaveFailedNotice),
        SyncNoticeKind.bulkFailed => Future.value(
          str.bulkFailedNotice(notice.count ?? 0),
        ),
        SyncNoticeKind.saveFailed => rejectionTextFor(
          store,
          code: notice.code,
          table: notice.table,
          rowId: notice.rowId,
        ),
      },
      builder: (context, snapshot) {
        final text = snapshot.data;
        if (text == null) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          child: Semantics(
            label: '동기화 안내',
            child: Text(
              text,
              key: const Key('sync-notice'),
              style: TextStyle(color: Theme.of(context).colorScheme.tertiary),
            ),
          ),
        );
      },
    );
  }
}
