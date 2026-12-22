import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/remote.dart';

import '../../support/app_harness.dart';
import '../../support/attach_steps.dart';
import '../../support/detail_steps.dart';

/// 첨부가 있는 빈 새 할 일은 정리되지 않는다 (spec §5.2, 4B-2 H-c 의 첨부 갈래, 4B-3 A31): 닫을 때 딸린 첨부 수(삭제 표시가 아닌 행 + 올리는 중)가 0 보다 크면
/// 제목·본문이 비어도 `purge_tasks` 를 보내지 않는다. 올리는 중에 상세를 닫아도 올리기는 이어지고 끝나면 행과 첨부가 남는다.
void main() {
  Future<void> afterClose(WidgetTester tester) async {
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester, rounds: 10);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await settle(tester);
  }

  Future<AppTestBed> openNewBlank(WidgetTester tester) async {
    final bed = await openAttachApp(
      tester,
      pro: true,
      size: const Size(500, 900),
      seed: (b) => b.harness.remote.installPurgeTasks(),
    );
    await openRow(tester, '장보기');
    await tapSettled(tester, semantics('상세 더보기'));
    await tapSettled(tester, semantics('더 보기'));
    await tapSettled(tester, semantics('저장 후 추가'));
    return bed;
  }

  int purgeCalls(AppTestBed bed) =>
      bed.harness.remote.rpcCalls.where((c) => c.name == 'purge_tasks').length;

  Future<List<Map<String, Object?>>> blanks(
    WidgetTester tester,
    AppTestBed bed,
  ) async {
    final rows = (await tester.runAsync(() => bed.harness.localTasks()))!;
    return rows
        .where((r) => r['title'] == '' && r['deleted_at'] == null)
        .toList();
  }

  testWidgets(
    '§5.2 A31 (1) 새 빈 할 일에 첨부를 올린 뒤 닫으면 정리되지 않고 행과 첨부가 남는다 (purge_tasks 0)',
    (tester) async {
      final bed = await openNewBlank(tester);
      expect(await blanks(tester, bed), hasLength(1));
      bed.filePicker.next = bed.filePicker.file(
        'keep.png',
        bytes: Uint8List(8),
      );
      await tapSettled(tester, semantics('첨부 추가'));
      await tapSettled(tester, semantics('파일'));
      await letUploadFinish(tester);
      expect(semantics('첨부 keep.png'), findsOneWidget);
      await pressEscape(tester);
      await afterClose(tester);
      expect(purgeCalls(bed), 0);
      expect(await blanks(tester, bed), hasLength(1), reason: '제목 없음 행이 남는다');
      expect(bed.harness.remote.tables['attachments'], hasLength(1));
      await closeApp(tester, bed);
    },
  );

  testWidgets('§5.2 A31 (2) 올리는 중에 상세를 닫아도 올리기는 계속되고 끝난 뒤 행과 첨부가 남는다 (정리 0)', (
    tester,
  ) async {
    final bed = await openNewBlank(tester);
    final gate = bed.harness.remote.uploadGate = Completer<void>();
    bed.filePicker.next = bed.filePicker.file('slow.png', bytes: Uint8List(8));
    await tapSettled(tester, semantics('첨부 추가'));
    await tapSettled(tester, semantics('파일'));
    expect(semantics('첨부 slow.png 올리는 중'), findsOneWidget);
    await pressEscape(tester);
    await afterClose(tester);
    expect(purgeCalls(bed), 0, reason: '올리는 중인 첨부도 딸린 첨부로 센다');
    gate.complete();
    await letUploadFinish(tester);
    expect(bed.harness.remote.tables['attachments'], hasLength(1));
    expect(await blanks(tester, bed), hasLength(1));
    expect(purgeCalls(bed), 0);
    await closeApp(tester, bed);
  });

  testWidgets('§5.2 올리기는 성공하고 행 읽기·당겨오기가 실패해도 닫을 때 정리하지 않고, 당겨오기가 되면 줄이 보인다', (
    tester,
  ) async {
    final bed = await openNewBlank(tester);
    final remote = bed.harness.remote;
    remote.fetchRowErrors.add(const RemoteException.network());
    remote.fetchErrorsByTable['attachments'] = [
      for (var i = 0; i < 100; i++) const RemoteException.network(),
    ];
    bed.filePicker.next = bed.filePicker.file(
      'unread.png',
      bytes: Uint8List(8),
    );
    await tapSettled(tester, semantics('첨부 추가'));
    await tapSettled(tester, semantics('파일'));
    await letUploadFinish(tester);
    expect(remote.tables['attachments'], hasLength(1), reason: '서버에는 올라갔다');
    expect(remote.storage, hasLength(1));
    await pressEscape(tester);
    await afterClose(tester);
    expect(purgeCalls(bed), 0, reason: '로컬에 행이 없어도 정리하면 서버 첨부까지 사라진다');
    expect(await blanks(tester, bed), hasLength(1));
    // 다시 열고 닫아도(이제 새로 만든 행이 아니다) 정리하지 않는다. 당겨오기가 되면 줄이 보인다.
    await openRow(tester, '제목 없음');
    remote.fetchErrorsByTable.remove('attachments');
    await tester.runAsync(() => bed.harness.engine.pull());
    await settle(tester, rounds: 10);
    expect(semantics('첨부 unread.png'), findsOneWidget);
    await pressEscape(tester);
    await afterClose(tester);
    expect(purgeCalls(bed), 0);
    expect(await blanks(tester, bed), hasLength(1));
    await closeApp(tester, bed);
  });

  testWidgets('§5.2 A31 (3) 회귀: 첨부 없는 빈 새 할 일은 4B-2 대로 닫으면 정리된다', (
    tester,
  ) async {
    final bed = await openNewBlank(tester);
    expect(await blanks(tester, bed), hasLength(1));
    await pressEscape(tester);
    await afterClose(tester);
    expect(purgeCalls(bed), 1);
    expect(await blanks(tester, bed), isEmpty);
    await closeApp(tester, bed);
  });
}
