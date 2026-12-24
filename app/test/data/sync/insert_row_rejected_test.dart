@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/sync_harness.dart';

/// 메뉴 「새로 만들기」(목록·태그)를 서버가 거절할 때 (spec §5.11.12, 00 §8.1, 4A-1 계약 단계 3 Q-a·A26).
void main() {
  late SyncHarness h;
  late List<SyncNotice> notices;

  setUp(() async {
    h = SyncHarness.create();
    await h.seedInbox();
    notices = [];
    h.engine.notices.listen(notices.add);
  });

  tearDown(() => h.dispose());

  group('00 §8.1 §7.1 넣기 거절 (4A-1 계약 A26)', () {
    for (final (status, code) in <(int, String)>[
      (422, 'LIMIT_EXCEEDED'),
      (400, 'VALIDATION'),
    ]) {
      test(
        '§8.1 목록 넣기를 서버가 $status $code 로 거절하면 로컬 행·대기열 항목이 지워지고 「저장 못 함」 안내가 한 번 나간다',
        () async {
          h.remote.insertRowErrors.add(
            RemoteException(status: status, message: code),
          );
          final id = await h.engine.createList('한도 목록');
          expect(
            await h.store.getRow('lists', id),
            isNotNull,
            reason: '로컬 먼저: 보내기 전에는 보인다',
          );
          await h.engine.idle();

          expect(
            await h.store.getRow('lists', id),
            isNull,
            reason: '거절된 행은 로컬에서 정리된다',
          );
          expect(await h.store.queueEntries(), isEmpty);
          expect(
            await h.store.watchSyncError().first,
            isNull,
            reason: '코드 그대로의 「동기화 오류」 줄은 없다',
          );
          expect(notices.map((n) => n.kind), [SyncNoticeKind.saveFailed]);
          expect(
            h.remote.insertedRows.where((e) => e.table == 'lists'),
            hasLength(2),
            reason: '확인하려고 한 번만 더 보낸다 (00 §8.3)',
          );
        },
      );
    }

    test('§8.1 태그 넣기 거절도 같다: 로컬 태그가 지워진다', () async {
      h.remote.insertRowErrors.add(
        const RemoteException(status: 422, message: 'LIMIT_EXCEEDED'),
      );
      final id = await h.engine.createTag('한도 태그');
      await h.engine.idle();

      expect(await h.store.getRow('tags', id), isNull);
      expect(await h.store.queueEntries(), isEmpty);
      expect(notices.map((n) => n.kind), [SyncNoticeKind.saveFailed]);
    });

    test(
      '§7.1 4A-2 K6 안내가 서버 거절 코드와 대상 테이블을 싣는다 (화면이 문구 표로 바꿔 쓴다): 목록 LIMIT_EXCEEDED → lists, 태그 VALIDATION → tags',
      () async {
        h.remote.insertRowErrors.add(
          const RemoteException(status: 422, message: 'LIMIT_EXCEEDED'),
        );
        await h.engine.createList('한도 목록');
        await h.engine.idle();
        h.remote.insertRowErrors.add(
          const RemoteException(status: 400, message: ' VALIDATION '),
        );
        await h.engine.createTag('검증 태그');
        await h.engine.idle();

        expect(
          [for (final n in notices) (n.table, n.code)],
          [('lists', 'LIMIT_EXCEEDED'), ('tags', 'VALIDATION')],
        );
      },
    );

    test('§8.1 거절된 항목 뒤의 다른 쓰기는 계속 서버로 간다', () async {
      h.remote.insertRowErrors.add(
        const RemoteException(status: 422, message: 'LIMIT_EXCEEDED'),
      );
      await h.engine.createList('거절');
      final okId = await h.engine.createList('통과');
      await h.engine.idle();

      expect(await h.store.getRow('lists', okId), isNotNull);
      expect(
        h.remote.insertedRows
            .where((e) => e.table == 'lists')
            .map((e) => e.row['name']),
        ['거절', '거절', '통과'],
      );
    });

    test('§8.1 일시 오류(네트워크)면 지우지 않고 보류로 남긴다 (회귀)', () async {
      h.remote.insertRowErrors.add(const RemoteException.network());
      final id = await h.engine.createList('나중에');
      await h.engine.idle();

      expect(await h.store.getRow('lists', id), isNotNull);
      expect((await h.store.queueEntries()).single.isPending, isTrue);
      expect(notices, isEmpty);
    });
  });
}
