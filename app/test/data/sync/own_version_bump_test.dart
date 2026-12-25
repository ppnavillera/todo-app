import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/conflict_steps.dart';
import '../../support/rows.dart';

/// 뒤에 쌓인 수정의 기대 version 은 **내 쓰기가 올린 만큼만** 올린다 (00 §8.3). 남의 수정이 섞인 version 을 받으면
/// 뒤의 저장이 견주지 않고 덮는다 (사전 검토 A1·A5, Q212 ②).
void main() {
  const changed = SyncNoticeKind.changedElsewhere;

  Future<void> saveContent(ConflictBed bed, String id, String text) =>
      bed.h.engine.updateTask(
        id,
        {'content': text},
        autosave: true,
        seen: {'content': '우유'},
      );

  group('§8.3 A1 체크 항목 완료(R9) 뒤의 할 일 저장', () {
    test('§8.3 끊긴 채 체크·본문 저장, 남이 본문을 바꿈 → 내 글, 남의 글은 보관·안내', () async {
      final bed = await ConflictBed.start();
      bed.offlineOnce();
      await bed.h.engine.setChecklistItemChecked('i0', checked: true);
      await saveContent(bed, 'x', '내 메모');
      await bed.h.engine.idle();
      bed.other('tasks', 'x', {'content': '남의 메모'});
      await bed.online();
      expect(bed.serverValue('tasks', 'x', 'content'), '내 메모');
      expect(await bed.held('content'), ['남의 메모']);
      expect(bed.kinds, [changed]);
      await bed.dispose();
    });

    test('§8.3 Q179 다시 켠 뒤 보내면 서버 값, 내 글은 보관·안내', () async {
      final bed = await ConflictBed.start();
      bed.offlineOnce();
      await bed.h.engine.setChecklistItemChecked('i0', checked: true);
      await saveContent(bed, 'x', '내 메모');
      await bed.h.engine.idle();
      bed.other('tasks', 'x', {'content': '남의 메모'});
      bed.restart();
      await bed.online();
      expect(bed.serverValue('tasks', 'x', 'content'), '남의 메모');
      expect(await bed.held('content'), ['내 메모']);
      expect(bed.kinds, [changed]);
      await bed.dispose();
    });

    test('§8.3 온라인: 남의 본문을 당겨오기 전에 체크하고 본문 저장 → 견준다', () async {
      final bed = await ConflictBed.start();
      bed.other('tasks', 'x', {'content': '남의 메모'});
      bed.h.remote.fetchErrors.addAll([
        const RemoteException.network(),
        const RemoteException.network(),
      ]);
      await bed.h.engine.setChecklistItemChecked('i0', checked: true);
      await bed.h.engine.idle();
      await saveContent(bed, 'x', '내 메모');
      await bed.h.engine.idle();
      bed.h.remote.fetchErrors.clear();
      await bed.online();
      expect(bed.serverValue('tasks', 'x', 'content'), '내 메모');
      expect(await bed.held('content'), ['남의 메모']);
      expect(bed.kinds, [changed]);
      await bed.dispose();
    });

    test('§8.3 남의 수정이 없으면 체크 뒤 본문 저장은 충돌 없이 반영된다', () async {
      final bed = await ConflictBed.start();
      bed.offlineOnce();
      await bed.h.engine.setChecklistItemChecked('i0', checked: true);
      await saveContent(bed, 'x', '내 메모');
      await bed.h.engine.idle();
      await bed.online();
      expect(bed.serverValue('tasks', 'x', 'content'), '내 메모');
      expect(await bed.held('content'), isEmpty);
      expect(bed.notices, isEmpty);
      await bed.dispose();
    });

    test('§8.1 남의 수정이 없으면 끊긴 채 체크 두 번 뒤의 완료가 그대로 반영된다', () async {
      final bed = await ConflictBed.start();
      bed.offlineOnce();
      await bed.h.engine.setChecklistItemChecked('i0', checked: true);
      await bed.h.engine.setChecklistItemChecked('i0', checked: false);
      await bed.h.engine.completeTask('x');
      await bed.h.engine.idle();
      await bed.online();
      expect(bed.serverValue('tasks', 'x', 'status'), 'completed');
      expect(bed.notices, isEmpty);
      expect(
        (await bed.h.store.queueEntries()).where((e) => e.isPending),
        isEmpty,
      );
      await bed.dispose();
    });
  });

  group('§8.3 A5 체크리스트 전환의 응답을 잃은 뒤', () {
    Future<ConflictBed> switched({String content = '우유'}) async {
      final bed = await ConflictBed.start(kind: 'text', content: content);
      bed.loseFirstResponse('switch_task_to_checklist');
      await bed.h.engine.switchToChecklist('x');
      return bed;
    }

    test('§8.3 뒤에 고친 제목을 남도 고침 → 내 제목, 남의 제목은 보관·안내', () async {
      final bed = await switched();
      await bed.h.engine.updateTask(
        'x',
        {'title': '내 제목'},
        autosave: true,
        seen: {'title': '장보기'},
      );
      await bed.h.engine.idle();
      bed.other('tasks', 'x', {'title': '남의 제목'});
      await bed.online();
      expect(bed.serverValue('tasks', 'x', 'title'), '내 제목');
      expect(await bed.held('title'), ['남의 제목']);
      await bed.dispose();
    });

    test('§8.3 Q179 다시 켠 뒤 보내면 서버 제목, 내 제목은 보관·안내', () async {
      final bed = await switched();
      await bed.h.engine.updateTask(
        'x',
        {'title': '내 제목'},
        autosave: true,
        seen: {'title': '장보기'},
      );
      await bed.h.engine.idle();
      bed.other('tasks', 'x', {'title': '남의 제목'});
      bed.restart();
      await bed.online();
      expect(bed.serverValue('tasks', 'x', 'title'), '남의 제목');
      expect(await bed.held('title'), ['내 제목']);
      await bed.dispose();
    });

    test('§8.3 남의 수정이 없으면 뒤의 제목은 안내 없이 반영된다', () async {
      final bed = await switched();
      await bed.h.engine.updateTask(
        'x',
        {'title': '내 제목'},
        autosave: true,
        seen: {'title': '장보기'},
      );
      await bed.h.engine.idle();
      await bed.online();
      expect(bed.serverValue('tasks', 'x', 'title'), '내 제목');
      expect(bed.serverValue('tasks', 'x', 'content'), '');
      expect(await bed.held('title'), isEmpty);
      expect(bed.notices, isEmpty);
      await bed.dispose();
    });
  });

  group('§8.3 Q212 ② 완료 RPC 뒤', () {
    Future<ConflictBed> withChild() async {
      final bed = await ConflictBed.start(kind: 'text');
      bed.h.remote.addTask({
        ...serverTask(id: 'c', changedAt: ConflictBed.at, title: '하위'),
        'content': '우유',
        'parent_id': 'x',
      });
      await bed.h.engine.pull();
      await bed.h.engine.idle();
      return bed;
    }

    test('§8.3 함께 닫힌 하위의 뒤 본문 저장: 남의 본문은 보관·안내', () async {
      final bed = await withChild();
      bed.offlineOnce();
      await bed.h.engine.completeTask('x');
      await saveContent(bed, 'c', '내 메모');
      await bed.h.engine.idle();
      bed.other('tasks', 'c', {'content': '남의 메모'});
      await bed.online();
      expect(bed.serverValue('tasks', 'c', 'content'), '내 메모');
      expect(await bed.held('content'), ['남의 메모']);
      expect(bed.kinds, [changed]);
      await bed.dispose();
    });

    test('§8.3 남의 수정이 없으면 함께 닫힌 하위의 뒤 저장·되돌리기는 그대로 반영된다', () async {
      final bed = await withChild();
      bed.offlineOnce();
      await bed.h.engine.completeTask('x');
      await saveContent(bed, 'c', '내 메모');
      await bed.h.engine.reopenTask('c');
      await bed.h.engine.idle();
      await bed.online();
      expect(bed.serverValue('tasks', 'c', 'content'), '내 메모');
      expect(bed.serverValue('tasks', 'c', 'status'), 'open');
      expect(bed.notices, isEmpty);
      await bed.dispose();
    });

    test('§8.3 완료 응답을 잃은 뒤 다시 보내 version 충돌: 부모·하위의 남의 본문을 견준다', () async {
      final bed = await withChild();
      bed.loseFirstResponse('set_task_status');
      await bed.h.engine.completeTask('x');
      await saveContent(bed, 'x', '내 부모 메모');
      await saveContent(bed, 'c', '내 메모');
      await bed.h.engine.idle();
      bed.other('tasks', 'x', {'content': '남의 부모 메모'});
      bed.other('tasks', 'c', {'content': '남의 메모'});
      await bed.online();
      expect(bed.serverValue('tasks', 'x', 'content'), '내 부모 메모');
      expect(bed.serverValue('tasks', 'c', 'content'), '내 메모');
      expect(await bed.held('content'), unorderedEquals(['남의 부모 메모', '남의 메모']));
      await bed.dispose();
    });

    test(
      '§7.7 §8.3 다시 보낸 완료 RPC 가 저장된 결과(지금 행)를 돌려줌: 뒤 본문 저장이 남의 본문을 덮지 않는다',
      () async {
        final bed = await ConflictBed.start(kind: 'text');
        final real = bed.h.remote.rpcHandlers['set_task_status']!;
        var applied = false;
        // 서버의 멱등 갈래(완료 사본이 이미 있으면 지금 행을 돌려준다)를 흉내 낸다: 첫 응답은 잃는다.
        bed.h.remote.rpcHandlers['set_task_status'] = (args) {
          if (!applied) {
            applied = true;
            real(args);
            throw const RemoteException.network('response lost');
          }
          return {
            'task': Map<String, Object?>.from(
              bed.h.remote.serverTaskById('x')!,
            ),
            'completedChildIds': <String>[],
          };
        };
        await bed.h.engine.completeTask('x');
        await saveContent(bed, 'x', '내 메모');
        await bed.h.engine.idle();
        bed.other('tasks', 'x', {'content': '남의 메모'});
        await bed.online();
        expect(bed.serverValue('tasks', 'x', 'content'), '내 메모');
        expect(await bed.held('content'), ['남의 메모']);
        await bed.dispose();
      },
    );
  });
}
