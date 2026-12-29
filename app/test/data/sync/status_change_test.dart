import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/conflict_steps.dart';
import '../../support/rows.dart';

/// 상태 바꾸기와 그 되돌리기의 저장 경로 (6A D9·D11, §5.11.6, 00 §8.3). 화면의 ↶ 와 「계획 취소」가 쓴다.
const _done = '2026-11-01T03:00:00.000000+00:00';

Future<ConflictBed> _bed() async {
  final bed = await ConflictBed.start(kind: 'text');
  for (final (id, parent, status) in [
    ('y', null, 'completed'),
    ('z', 'y', 'open'),
  ]) {
    bed.h.remote.addTask({
      ...serverTask(id: id, changedAt: bed.h.remote.nowText, title: id),
      'parent_id': parent,
      'status': status,
      'completed_at': status == 'completed' ? _done : null,
    });
  }
  await bed.h.engine.pull();
  await bed.h.engine.idle();
  return bed;
}

Object? _server(ConflictBed bed, String id, String field) =>
    bed.serverValue('tasks', id, field);

void main() {
  test('§5.11.6 「계획 취소」는 그 할 일만 포기하고 되돌리면 미완료다', () async {
    final bed = await _bed();
    expect(
      await bed.h.engine.changeStatus('x', from: 'open', to: 'abandoned'),
      isTrue,
    );
    await bed.h.engine.idle();
    expect(_server(bed, 'x', 'status'), 'abandoned');
    expect(_server(bed, 'x', 'completed_at'), isNotNull);
    await bed.h.engine.changeStatus('x', from: 'abandoned', to: 'open');
    await bed.h.engine.idle();
    expect(_server(bed, 'x', 'status'), 'open');
    expect(_server(bed, 'x', 'completed_at'), isNull);
    await bed.dispose();
  });

  test('§5.11.6 D11 「취소 완료」를 ↶ 하면 원래 완료 시각이고 열린 하위는 열려 있다', () async {
    final bed = await _bed();
    await bed.h.engine.changeStatus('y', from: 'completed', to: 'open');
    await bed.h.engine.idle();
    await bed.h.engine.changeStatus(
      'y',
      from: 'open',
      to: 'completed',
      completedAt: _done,
    );
    await bed.h.engine.idle();
    expect(_server(bed, 'y', 'status'), 'completed');
    expect(_server(bed, 'y', 'completed_at'), _done);
    expect(_server(bed, 'z', 'status'), 'open');
    await bed.dispose();
  });

  test('00 §8.3 상태가 이미 달라졌으면 ↶ 는 그대로 둔다 (남의 포기를 되돌리지 않는다)', () async {
    final bed = await _bed();
    await bed.h.engine.completeTask('x');
    await bed.h.engine.idle();
    bed.other('tasks', 'x', {'status': 'abandoned'});
    await bed.h.engine.pull();
    await bed.h.engine.idle();
    expect(
      await bed.h.engine.changeStatus('x', from: 'completed', to: 'open'),
      isFalse,
    );
    await bed.h.engine.idle();
    expect(_server(bed, 'x', 'status'), 'abandoned');
    await bed.dispose();
  });

  test('00 §8.3 완료가 충돌하면 뒤에 선 ↶ 도 서버 상태를 덮지 않는다', () async {
    final bed = await _bed();
    bed.offlineOnce();
    await bed.h.engine.completeTask('x');
    await bed.h.engine.idle();
    bed.other('tasks', 'x', {'status': 'abandoned'});
    await bed.h.engine.changeStatus('x', from: 'completed', to: 'open');
    await bed.online();
    expect(_server(bed, 'x', 'status'), 'abandoned');
    expect((await bed.h.localTask('x'))!['status'], 'abandoned');
    expect(bed.kinds, contains(SyncNoticeKind.changedElsewhere));
    await bed.dispose();
  });

  test('§5.9.7 반복 할 일은 닫지 않는다 (6A-2 까지)', () async {
    final bed = await _bed();
    bed.other('tasks', 'x', {
      'repeat_rule': 'FREQ=DAILY',
      'start_local': '2026-11-10',
    });
    await bed.h.engine.pull();
    await bed.h.engine.idle();
    expect(
      await bed.h.engine.changeStatus('x', from: 'open', to: 'abandoned'),
      isFalse,
    );
    await bed.dispose();
  });
}
