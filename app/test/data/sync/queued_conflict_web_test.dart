import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/core/clock/scheduler.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/fake_remote.dart';
import '../../support/memory_local_store.dart';
import '../../support/rows.dart';

/// 쌓인 수정의 사슬 판정을 VM 과 Chrome 둘 다에서 본다 (00 §8.3, Q178·Q179). 디버그 웹 컴파일러에서만 깨진 일이 있어
/// (`kept_resend_web_test.dart`) `flutter test --platform chrome` 으로도 돌린다. drift(`dart:ffi`)는 쓰지 않는다.
class _Store extends MemoryLocalStore {
  @override
  Future<LocalList?> inboxList() async =>
      const LocalList(id: 'list-inbox', name: '받은편지함', isInbox: true);
}

void main() {
  test(
    '§8.3 Q178·Q179 다시 켬: 제목·본문 두 수정을 견줘 서버 값을 두고 마지막 글을 한 번씩 보관한다',
    () async {
      final clock = FakeClock(DateTime.utc(2026, 11, 10, 9));
      final remote = FakeRemote(clock, userId: 'user-a')
        ..addList(
          serverList(
            id: 'list-inbox',
            changedAt: '2026-11-10T08:00:00.000000+00:00',
          ),
        )
        ..addTask(
          serverTask(
            id: 'x',
            changedAt: '2026-11-10T08:30:00.000000+00:00',
            title: '가',
          ),
        );
      final store = _Store();
      SyncEngine engine() => SyncEngine(
        userId: 'user-a',
        remote: remote,
        store: store,
        clock: clock,
        scheduler: FakeScheduler(clock),
        sessions: FakeSessionRefresher(),
        newId: () => 'unused',
      );
      Future<void> settle(SyncEngine e) async {
        await e.idle();
        await pumpEventQueue(times: 100);
        await e.idle();
      }

      final before = engine();
      await before.pull();
      await settle(before);
      remote.rejectUpdateFor['x'] = const RemoteException.network();
      await before.updateTask('x', {'title': '제목 1'}, autosave: true);
      await before.updateTask('x', {'title': '제목 2'}, autosave: true);
      await before.updateTask('x', {'content': '내 본문'}, autosave: true);
      await settle(before);
      before.dispose();

      final row = remote.serverTaskById('x')!;
      row
        ..['title'] = '남의 제목'
        ..['content'] = '남의 본문'
        ..['version'] = 2
        ..['changed_at'] = remote.nowText;
      remote.rejectUpdateFor.clear();

      final after = engine();
      final notices = <SyncNotice>[];
      after.notices.listen(notices.add);
      await after.flush(force: true);
      await settle(after);

      expect(remote.serverTaskById('x')!['title'], '남의 제목');
      expect(remote.serverTaskById('x')!['content'], '남의 본문');
      expect((await store.getRow('tasks', 'x'))!['title'], '남의 제목');
      expect((await store.getRow('tasks', 'x'))!['content'], '남의 본문');
      expect(notices.map((n) => n.kind), [SyncNoticeKind.changedElsewhere]);
      final entries = await store.queueEntries();
      expect(entries.where((e) => e.isPending), isEmpty);
      final held = [
        for (final e in entries)
          if (e.status == queueHeld) e.payload['held']! as Map,
      ];
      expect(held.map((h) => (h['title'], h['content'])), [('제목 2', '내 본문')]);
      after.dispose();
      await store.close();
    },
  );
}
