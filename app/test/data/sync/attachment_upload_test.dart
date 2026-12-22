@TestOn('vm')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/platform/files/file_picker_port.dart';

import '../../support/detail_engine.dart';
import '../../support/fake_ports.dart';
import '../../support/sync_harness.dart';

/// §5.8 첨부 올리기 엔진 (4B-3 단계 4, A20·A21): 행 먼저(T6) → 객체 올리기 → 서버 행 읽기. 실패하면 행을 지우고 `delete_row` 를 대기열에 넣는다
/// (00 §5.3, ITEM-154 step 3). 가짜 원격·가짜 시계, 실제 네트워크 없음.
void main() {
  late SyncHarness h;
  late FakeFilePicker picker;

  Future<SyncHarness> start({bool pro = false}) async {
    final harness = await detailEngineHarness(pro: pro);
    harness.remote.tables['plan_limits']!.last['max_uploads_per_day'] = 199;
    harness.remote.installAttachmentTriggers(perDay: pro ? 199 : 1);
    await addServerTask(harness, 't1');
    await addServerTask(harness, 't2');
    await harness.engine.pull();
    await harness.engine.idle();
    return harness;
  }

  setUp(() async {
    h = await start();
    picker = FakeFilePicker();
  });

  tearDown(() => h.dispose());

  /// 비동기 일이 이어질 수 있게 이벤트 큐를 충분히 비운다.
  Future<void> pump() => pumpEventQueue(times: 400);

  List<String> attachCalls() => [
    for (final c in h.remote.callLog)
      if (c.contains(':attachments:') ||
          c.startsWith('upload:') ||
          c.startsWith('removeObjects:') ||
          c.startsWith('sign:'))
        c,
  ];

  Future<List<QueueEntry>> deleteEntries() async => [
    for (final e in await h.store.queueEntries())
      if (e.kind == queueDeleteRow) e,
  ];

  /// 비동기가 가라앉은 뒤 결과를 받는다.
  Future<AttachResult> settleAttach(Future<AttachResult> future) async {
    await pump();
    return future;
  }

  PickedFile png({String name = 'a.png', int size = 4}) =>
      picker.file(name, size: size, bytes: Uint8List(size));

  group('§5.8·00 §5.3 정상: 행 먼저 → 객체 올리기 → 서버 행 읽기 (A20 ①)', () {
    test(
      '호출 순서 [insertRow, upload, fetchRow], 로컬 행 1, 올리는 중 표지는 올리는 동안만 있다, 크기·종류·경로가 §4.7 대로',
      () async {
        picker.next = png(name: '사진.PNG', size: 7);
        final gate = h.remote.uploadGate = Completer<void>();
        final future = h.engine.attachFile('t1', picker, PickKind.any);
        await pump();
        expect(h.engine.uploadingAttachments.map((e) => e.fileName), [
          '사진.PNG',
        ]);
        expect(
          await h.store.allRows('attachments'),
          isEmpty,
          reason: '올리기가 끝나기 전에는 로컬 행이 없다',
        );
        gate.complete();
        final result = await settleAttach(future);

        expect(result.outcome, AttachOutcome.uploaded);
        final id = result.attachmentId!;
        expect(attachCalls(), [
          'insertRow:attachments:$id',
          'upload:user-a/t1/$id',
          'fetchRow:attachments:$id',
        ]);
        expect(h.engine.uploadingAttachments, isEmpty);
        final local = (await h.store.allRows('attachments')).single;
        expect(local['file_name'], '사진.PNG');
        expect(local['mime_type'], 'image/png');
        expect(local['size'], 7);
        expect(local['storage_path'], 'user-a/t1/$id');
        expect(local['task_id'], 't1');
        expect(local['deleted_at'], isNull);
        expect(local['created_at'], isNotNull, reason: '서버가 정한 시각을 받아 쓴다');
        expect(h.remote.storage.keys, ['user-a/t1/$id']);
        expect(h.remote.storage['user-a/t1/$id']!.contentType, 'image/png');
        expect(
          picker.clearCalls,
          1,
          reason: '안드로이드 캐시 복사본은 올리기가 끝난 뒤 지운다 (A21)',
        );
      },
    );

    test('§5.8 고르기 종류가 포트로 그대로 전달된다 (사진 선택 = image, 파일 = any)', () async {
      picker.next = null;
      await h.engine.attachFile('t1', picker, PickKind.image);
      await h.engine.attachFile('t1', picker, PickKind.any);
      expect(picker.pickCalls, [PickKind.image, PickKind.any]);
    });
  });

  group('§5.8 올리기 실패 보상 (ITEM-154 step 3, A20 ②③⑤⑪)', () {
    test(
      '객체 올리기 실패: [insertRow, upload, removeObjects], 로컬 행 0, 대기열 delete_row 1건, 하루 업로드는 소진되지 않는다',
      () async {
        h.remote.deleteRowErrors.add(const RemoteException.network());
        h.remote.uploadErrors.add(const RemoteException.network('abort'));
        picker.next = png();
        final result = await settleAttach(
          h.engine.attachFile('t1', picker, PickKind.any),
        );

        expect(result.outcome, AttachOutcome.failed);
        final id = h.remote.callLog
            .firstWhere((c) => c.startsWith('insertRow:attachments:'))
            .split(':')
            .last;
        expect(attachCalls().take(3), [
          'insertRow:attachments:$id',
          'upload:user-a/t1/$id',
          'removeObjects:user-a/t1/$id',
        ]);
        expect(await h.store.allRows('attachments'), isEmpty);
        expect(h.engine.uploadingAttachments, isEmpty);
        final entries = await deleteEntries();
        expect(entries, hasLength(1), reason: '지우기가 서버에 못 나가면 대기열에 남는다 (⑤)');
        expect(entries.single.payload, {'table': 'attachments', 'id': id});
        expect(
          h.remote.tables['attachments'],
          hasLength(1),
          reason: '서버엔 아직 행이 있다 (지우기 전)',
        );

        await h.engine.flush(force: true); // 연결이 돌아온 뒤 대기열이 나간다
        await h.engine.idle();
        expect(h.remote.tables['attachments'], isEmpty, reason: '복구 뒤 서버 행 0');
        expect(await deleteEntries(), isEmpty);
      },
    );

    test(
      '올리기 실패가 하루 업로드를 소진하지 않는다: 같은 무료 계정으로 바로 이어서 올리면 성공한다 (완전 삭제라 지난 24시간 수에서 빠진다)',
      () async {
        h.remote.uploadErrors.add(const RemoteException.network('abort'));
        picker.next = png();
        expect(
          (await settleAttach(
            h.engine.attachFile('t1', picker, PickKind.any),
          )).outcome,
          AttachOutcome.failed,
        );
        await h.engine.idle();
        await pump();
        expect(h.remote.tables['attachments'], isEmpty);
        picker.next = png();
        final second = await settleAttach(
          h.engine.attachFile('t1', picker, PickKind.any),
        );
        expect(second.outcome, AttachOutcome.uploaded);
        expect(h.remote.tables['attachments'], hasLength(1));
      },
    );

    test(
      '행 넣기 시간 초과(서버엔 닿았다): 로컬 0, delete_row 대기열, 안내 갈래(failed), 서버에 닿은 행은 복구 뒤 지워진다',
      () async {
        h.remote.applyThenHangInsertRows = 1;
        picker.next = png();
        final future = h.engine.attachFile('t1', picker, PickKind.any);
        await pump();
        expect(
          h.remote.tables['attachments'],
          hasLength(1),
          reason: '서버는 행을 저장했다',
        );
        h.scheduler.advance(
          const Duration(milliseconds: remoteRequestTimeoutMs),
        );
        final result = await settleAttach(future);

        expect(result.outcome, AttachOutcome.failed);
        expect(
          h.remote.uploadAttempts,
          isEmpty,
          reason: '행이 안 들어간 것으로 보고 객체는 올리지 않는다',
        );
        expect(await h.store.allRows('attachments'), isEmpty);
        await h.engine.idle();
        await pump();
        expect(
          h.remote.tables['attachments'],
          isEmpty,
          reason: '같은 id 로 지우기를 보냈다',
        );
      },
    );

    test(
      '올리기가 시간 제한(attachmentUploadTimeoutMs)을 넘으면 실패 처리: 1ms 전에는 아직 올리는 중, 그 뒤엔 보상 (A20 ⑩)',
      () async {
        h.remote.uploadGate = Completer<void>(); // 끝나지 않는 올리기
        picker.next = png();
        final future = h.engine.attachFile('t1', picker, PickKind.any);
        await pump();
        h.scheduler.advance(
          const Duration(milliseconds: attachmentUploadTimeoutMs - 1),
        );
        await pump();
        expect(h.engine.uploadingAttachments, hasLength(1));
        h.scheduler.advance(const Duration(milliseconds: 1));
        final result = await settleAttach(future);
        expect(result.outcome, AttachOutcome.failed);
        expect(h.engine.uploadingAttachments, isEmpty);
        expect(h.remote.removedPaths, hasLength(1));
      },
    );

    test('끊기 신호(resetConnections)가 오면 올리기를 끝내고 실패 보상을 한다 (A20 ⑪)', () async {
      h.remote.uploadGate = Completer<void>();
      picker.next = png();
      final future = h.engine.attachFile('t1', picker, PickKind.any);
      await pump();
      expect(h.engine.uploadingAttachments, hasLength(1));
      h.engine.networkRecovered();
      final result = await settleAttach(future);
      expect(result.outcome, AttachOutcome.failed);
      expect(await h.store.allRows('attachments'), isEmpty);
      expect(h.engine.uploadingAttachments, isEmpty);
    });
  });

  group('§5.8·§7.7 한도 (A19 ⑪⑰, A20 ④⑭⑬)', () {
    test(
      '§7.7 예: 422 {LIMIT_EXCEEDED, limit 1, attempted 2} + 로컬 (무료·V0·D0) → 하루 문구 갈래(앞 0·뒤 1), 업로드 0·보상 0',
      () async {
        h.remote.insertRowErrors.add(
          RemoteException(
            status: 422,
            message: 'LIMIT_EXCEEDED',
            details: jsonEncode({'limit': 1, 'attempted': 2}),
          ),
        );
        picker.next = png();
        final result = await settleAttach(
          h.engine.attachFile('t1', picker, PickKind.any),
        );
        expect(result.outcome, AttachOutcome.dailyLimit);
        expect(result.dailyLimit, 1);
        expect(attachCalls(), hasLength(1), reason: '행 넣기 한 번뿐');
        expect(h.remote.uploadAttempts, isEmpty);
        expect(h.remote.removedPaths, isEmpty);
        expect(await deleteEntries(), isEmpty, reason: '행이 안 생겼으니 보상이 필요 없다');
        expect(h.engine.uploadingAttachments, isEmpty);
      },
    );

    test(
      '로컬이 모르는 하루 한도: 다른 기기가 방금 올린 행이 아직 당겨오지 않았을 때 서버가 거절하면 하루 갈래, 행·객체 정리 없음',
      () async {
        h.remote.addAttachment('other', 't2', createdAt: h.remote.nowText);
        picker.next = png();
        final result = await settleAttach(
          h.engine.attachFile('t1', picker, PickKind.any),
        );
        expect(result.outcome, AttachOutcome.dailyLimit);
        expect(h.remote.uploadAttempts, isEmpty);
        expect(
          h.remote.tables['attachments'],
          hasLength(1),
          reason: '다른 기기 행만 있다',
        );
      },
    );

    test(
      '로컬이 모르는 할 일당 한도(Pro): 로컬 19·서버 20 → 서버 거절 → 할 일 갈래 (A20 ⑭, V13 ⓑ)',
      () async {
        await h.dispose();
        h = await start(pro: true);
        for (var i = 0; i < 19; i++) {
          h.remote.addAttachment(
            'a$i',
            't1',
            createdAt: '2026-11-01T00:00:00.000000Z',
          );
        }
        await h.engine.pull();
        await h.engine.idle();
        h.remote.addAttachment(
          'a19',
          't1',
          createdAt: '2026-11-01T00:00:00.000000Z',
        ); // 로컬은 아직 모른다 (20번째)
        picker.next = png();
        final result = await settleAttach(
          h.engine.attachFile('t1', picker, PickKind.any),
        );
        expect(result.outcome, AttachOutcome.perTaskLimit);
        expect(h.remote.uploadAttempts, isEmpty);
        expect(h.remote.tables['attachments'], hasLength(20));
      },
    );

    test(
      '로컬 판정: 할 일당 한도는 하루 한도보다 먼저다 — Pro 유효 20개면 고르기 창을 열지 않는다 (A19 ⑤⑥)',
      () async {
        await h.dispose();
        h = await start(pro: true);
        for (var i = 0; i < 20; i++) {
          h.remote.addAttachment(
            'a$i',
            't1',
            createdAt: '2026-11-01T00:00:00.000000Z',
          );
        }
        await h.engine.pull();
        await h.engine.idle();
        expect(await h.engine.attachGate('t1'), AttachGate.perTaskLimit);
        final result = await h.engine.attachFile('t1', picker, PickKind.any);
        expect(result.outcome, AttachOutcome.perTaskLimit);
        expect(picker.pickCalls, isEmpty, reason: '판정이 선택 창보다 먼저 (캡처 27)');
        expect(attachCalls(), isEmpty, reason: '표·저장소 요청 0');
      },
    );

    test(
      '§5.8 하루 판정에 삭제 표시 행도 들어간다: 지난 24시간 안에 삭제 표시된 행 1개 + 유효 0(무료) → 하루 한도 (A19 ⑨, A20 ⑬)',
      () async {
        h.remote.addAttachment(
          'gone',
          't2',
          createdAt: h.remote.nowText,
          deletedAt: h.remote.nowText,
        );
        await h.engine.pull();
        await h.engine.idle();
        expect(await h.engine.attachGate('t1'), AttachGate.dailyLimit);
        final result = await h.engine.attachFile('t1', picker, PickKind.any);
        expect(result.outcome, AttachOutcome.dailyLimit);
        expect(result.dailyLimit, 1);
        expect(picker.pickCalls, isEmpty);
      },
    );

    test(
      '§5.8 24시간 경계: 만든 지 정확히 24시간이면 세지 않아 올릴 수 있고, 23시간 59분 59초면 센다 (A19 ⑩)',
      () async {
        final created = h.remote.nowText;
        h.remote.addAttachment('old', 't2', createdAt: created);
        await h.engine.pull();
        await h.engine.idle();
        h.clock.advance(const Duration(hours: 23, minutes: 59, seconds: 59));
        expect(await h.engine.attachGate('t1'), AttachGate.dailyLimit);
        h.clock.advance(const Duration(seconds: 1));
        expect(await h.engine.attachGate('t1'), AttachGate.allowed);
      },
    );
  });

  group('§5.8 올리기 전 판정과 고르기 (A20 ⑥⑦⑧, A21)', () {
    test('오프라인에서 시작하면 고르기 포트 호출 0회·서버 요청 0 (Q122 (1))', () async {
      h.net.online = false;
      final result = await h.engine.attachFile('t1', picker, PickKind.any);
      expect(result.outcome, AttachOutcome.offline);
      expect(picker.pickCalls, isEmpty);
      expect(attachCalls(), isEmpty);
      expect(await h.engine.attachGate('t1'), AttachGate.offline);
    });

    test('고르기를 취소하면(null) 아무 일도 없다: 모든 호출 0', () async {
      picker.next = null;
      final result = await h.engine.attachFile('t1', picker, PickKind.any);
      expect(result.outcome, AttachOutcome.cancelled);
      expect(attachCalls(), isEmpty);
      expect(await deleteEntries(), isEmpty);
    });

    test('고르기·읽기 실패(예외)는 안내 갈래이고 서버 요청이 없다 (A21)', () async {
      picker.pickError = const FilePickException();
      expect(
        (await h.engine.attachFile('t1', picker, PickKind.any)).outcome,
        AttachOutcome.readFailed,
      );
      picker.pickError = null;
      picker.next = png();
      picker.readError = const FilePickException('read');
      expect(
        (await h.engine.attachFile('t1', picker, PickKind.any)).outcome,
        AttachOutcome.readFailed,
      );
      expect(attachCalls(), isEmpty);
      expect(picker.clearCalls, 2, reason: '실패해도 캐시 복사본은 지운다');
    });

    test(
      '크기 초과(무료 10 MiB + 1 B)는 안내 갈래이고 행 넣기 0회·바이트도 읽지 않는다 (A20 ⑧)',
      () async {
        picker.next = picker.file(
          'big.png',
          size: attachmentMaxBytesFree + 1,
          bytes: Uint8List(4),
        );
        final result = await h.engine.attachFile('t1', picker, PickKind.any);
        expect(result.outcome, AttachOutcome.tooLarge);
        expect(result.maxBytes, attachmentMaxBytesFree);
        expect(attachCalls(), isEmpty);
        expect(picker.readCalls, 0, reason: '바이트는 크기 한도 검사 뒤에만 읽는다');
      },
    );

    test('크기가 한도와 같거나 0 바이트면 올라간다 (경계, A19 ⑫)', () async {
      picker.next = picker.file(
        'edge.png',
        size: attachmentMaxBytesFree,
        bytes: Uint8List(4),
      );
      expect(
        (await settleAttach(
          h.engine.attachFile('t1', picker, PickKind.any),
        )).outcome,
        AttachOutcome.uploaded,
      );
      await h.dispose();
      h = await start();
      picker = FakeFilePicker()
        ..next = FakeFilePicker().file('빈.txt', size: 0, bytes: Uint8List(0));
      expect(
        (await settleAttach(
          h.engine.attachFile('t1', picker, PickKind.any),
        )).outcome,
        AttachOutcome.uploaded,
      );
    });

    test('이름에 공백·한글이 있어도 올라가고, 저장 경로는 파일 이름을 쓰지 않는다 (A21, A19 ⑯)', () async {
      picker.next = png(name: '내 사진 (1).jpg');
      final result = await settleAttach(
        h.engine.attachFile('t1', picker, PickKind.any),
      );
      expect(result.outcome, AttachOutcome.uploaded);
      final path = h.remote.storage.keys.single;
      expect(path, 'user-a/t1/${result.attachmentId}');
      expect(path.contains('사진'), isFalse);
      expect(
        (await h.store.allRows('attachments')).single['mime_type'],
        'image/jpeg',
      );
    });

    test('휴지통의 할 일에는 올리지 않는다', () async {
      expect(await h.engine.attachGate('없는 할 일'), AttachGate.notFound);
    });
  });

  group('00 §5.3 새 할 일에 곧바로 첨부 (A20 ⑮)', () {
    test(
      '할 일 insert 가 대기열에 있으면 먼저 서버에 닿은 뒤에 첨부 행을 넣는다 (호출 순서 insert → insertRow → upload)',
      () async {
        h.remote.insertGate = Completer<void>(); // 서버가 할 일 넣기에 아직 답하지 않는다
        final taskId = (await h.engine.createTask('새 할 일'))!;
        await pump();
        picker.next = png();
        final future = h.engine.attachFile(taskId, picker, PickKind.any);
        await pump();
        expect(
          h.remote.callLog.where((c) => c.startsWith('insertRow:attachments')),
          isEmpty,
          reason: '할 일이 서버에 닿기 전에는 첨부 행을 넣지 않는다 (외래 키)',
        );
        h.remote.insertGate!.complete();
        final result = await settleAttach(future);
        expect(result.outcome, AttachOutcome.uploaded);
        final log = h.remote.callLog;
        expect(
          log.indexOf('insert:$taskId'),
          lessThan(
            log.indexWhere((c) => c.startsWith('insertRow:attachments')),
          ),
        );
        expect(h.remote.tables['attachments']!.single['task_id'], taskId);
      },
    );

    test('연결이 없어 할 일 insert 가 못 나가면 첨부 행·업로드 0회이고 안내 갈래다 (보상 불필요)', () async {
      h.remote.insertErrors.addAll([
        for (var i = 0; i < 6; i++) const RemoteException.network(),
      ]);
      final taskId = (await h.engine.createTask('새 할 일'))!;
      await pump();
      picker.next = png();
      final future = h.engine.attachFile(taskId, picker, PickKind.any);
      await pump();
      h.scheduler.advance(const Duration(milliseconds: remoteRequestTimeoutMs));
      final result = await settleAttach(future);
      expect(result.outcome, AttachOutcome.notFound);
      expect(attachCalls(), isEmpty);
      expect(h.remote.uploadAttempts, isEmpty);
      expect(await deleteEntries(), isEmpty);
    });
  });

  group('§5.8 R11 자기 실시간 신호: 올리는 중에는 줄이 하나뿐이다 (A20 ⑯)', () {
    List<AttachmentRecord> records(List<Map<String, Object?>> rows) => [
      for (final row in rows)
        AttachmentRecord(
          id: '${row['id']}',
          taskId: '${row['task_id']}',
          fileName: '${row['file_name']}',
          mimeType: row['mime_type'] as String?,
          size: row['size'] as int?,
          createdAt: '${row['created_at']}',
          isDeleted: row['deleted_at'] != null,
        ),
    ];

    test(
      '올리기 도중 같은 기기가 자기 행을 당겨와도 줄은 올리는 중 하나뿐(열 수 있는 줄 0), 끝나면 열 수 있는 한 줄',
      () async {
        final gate = h.remote.uploadGate = Completer<void>();
        picker.next = png();
        final future = h.engine.attachFile('t1', picker, PickKind.any);
        await pump();
        await h.engine.pull(); // 같은 기기의 실시간 신호로 당겨온 것과 같다
        await h.engine.idle();
        final rows = await h.store.allRows('attachments');
        expect(rows, hasLength(1), reason: '행은 로컬에 들어와 있다');
        var lines = attachmentLines(
          taskId: 't1',
          rows: records(rows),
          uploading: [for (final u in h.engine.uploadingAttachments) u.mark],
        );
        expect(lines, hasLength(1));
        expect(lines.single.isUploading, isTrue);
        expect(lines.where((l) => !l.isUploading), isEmpty);

        gate.complete();
        await settleAttach(future);
        lines = attachmentLines(
          taskId: 't1',
          rows: records(await h.store.allRows('attachments')),
          uploading: [for (final u in h.engine.uploadingAttachments) u.mark],
        );
        expect(lines.single.isUploading, isFalse);
      },
    );

    test(
      '올리기가 실패하면 당겨온 행도 함께 사라지고, 보상 지우기가 나가기 전에 다시 당겨와도 되살아나지 않는다',
      () async {
        h.remote.deleteRowErrors.addAll([
          const RemoteException.network(),
          const RemoteException.network(),
        ]);
        final gate = h.remote.uploadGate = Completer<void>();
        h.remote.uploadErrors.add(const RemoteException.network('abort'));
        picker.next = png();
        final future = h.engine.attachFile('t1', picker, PickKind.any);
        await pump();
        await h.engine.pull();
        await h.engine.idle();
        expect(await h.store.allRows('attachments'), hasLength(1));
        gate.complete();
        final result = await settleAttach(future);
        expect(result.outcome, AttachOutcome.failed);
        expect(await h.store.allRows('attachments'), isEmpty);
        await h.engine.pull(); // 서버엔 아직 행이 있다 (지우기가 못 나갔다)
        await h.engine.idle();
        expect(
          await h.store.allRows('attachments'),
          isEmpty,
          reason: '대기 중인 delete_row 가 있는 행은 되살리지 않는다',
        );
      },
    );
  });

  group('§5.2 올리는 중인 첨부는 딸린 첨부로 센다 (A20 ⑨, A31)', () {
    test(
      '올리는 동안 taskAttachmentCount 가 1이고, 상세가 닫혀도 올리기는 계속되어 끝나면 행이 남는다',
      () async {
        final gate = h.remote.uploadGate = Completer<void>();
        picker.next = png();
        final future = h.engine.attachFile('t1', picker, PickKind.any);
        await pump();
        expect(await h.engine.taskAttachmentCount('t1'), 1);
        expect(await h.engine.taskAttachmentCount('t2'), 0);
        expect(
          shouldPurgeEmptyTask(
            createdInThisDetail: true,
            opened: const OpenedCopy(title: '', content: ''),
            title: '',
            content: '',
            hasDependents: false,
            attachmentCount: await h.engine.taskAttachmentCount('t1'),
          ),
          isFalse,
        );
        gate.complete();
        expect((await settleAttach(future)).outcome, AttachOutcome.uploaded);
        expect(await h.engine.taskAttachmentCount('t1'), 1);
      },
    );
  });

  group('§5.2 올리기는 성공했는데 행을 읽지 못해도 딸린 첨부로 센다 (A31, 검수 1회차 권장 1)', () {
    /// 다른 기기가 그 첨부를 완전히 지웠다: 서버 행을 없애고 묘비를 남긴다.
    void deleteOnServer(String id) {
      h.remote.tables['attachments']!.removeWhere((r) => r['id'] == id);
      final now = h.remote.nowText;
      h.remote.addDeletion({
        'id': 'del-$id',
        'user_id': h.remote.userId,
        'created_at': now,
        'updated_at': now,
        'changed_at': now,
        'version': 1,
        'table_name': 'attachments',
        'row_id': id,
        'deleted_at': now,
      });
    }

    /// 올리기는 성공하고 이어지는 행 읽기와 당겨오기는 네트워크 오류인 상태.
    Future<String> uploadedButUnread() async {
      h.remote.fetchRowErrors.add(const RemoteException.network());
      h.remote.fetchErrorsByTable['attachments'] = [
        for (var i = 0; i < 100; i++) const RemoteException.network(),
      ];
      picker.next = png();
      final result = await settleAttach(
        h.engine.attachFile('t1', picker, PickKind.any),
      );
      expect(result.outcome, AttachOutcome.uploaded);
      expect(await h.store.allRows('attachments'), isEmpty);
      return result.attachmentId!;
    }

    test(
      '행이 로컬에 없어도 taskAttachmentCount 가 1 이고 빈 할 일 정리 판정이 거짓이다 (올리는 중 줄은 남지 않는다)',
      () async {
        await uploadedButUnread();
        expect(h.engine.uploadingAttachments, isEmpty);
        expect(
          (await h.engine.attachBlock('t2'))?.outcome,
          AttachOutcome.dailyLimit,
          reason: '무료의 하루 1개는 행을 못 받았어도 이미 썼다 (§5.8)',
        );
        expect(await h.engine.taskAttachmentCount('t1'), 1);
        expect(await h.engine.taskAttachmentCount('t2'), 0);
        await h.engine.pull();
        await pump();
        expect(
          await h.engine.taskAttachmentCount('t1'),
          1,
          reason: '당겨오기가 실패해도 남는다',
        );
      },
    );

    test('당겨오기로 행이 들어오면 한 번만 세고, 그 뒤 삭제가 당겨지면 세지 않는다', () async {
      final id = await uploadedButUnread();
      h.remote.fetchErrorsByTable.remove('attachments');
      await h.engine.pull();
      await h.engine.idle();
      expect(await h.store.allRows('attachments'), hasLength(1));
      expect(await h.engine.taskAttachmentCount('t1'), 1);
      deleteOnServer(id);
      await h.engine.pull();
      await h.engine.idle();
      expect(await h.store.allRows('attachments'), isEmpty);
      expect(await h.engine.taskAttachmentCount('t1'), 0);
    });

    test('행이 들어온 것을 세기 전에 묘비가 와도 세지 않는다', () async {
      final id = await uploadedButUnread();
      h.remote.fetchErrorsByTable.remove('attachments');
      await h.engine.pull();
      await h.engine.idle();
      deleteOnServer(id);
      await h.engine.pull();
      await h.engine.idle();
      expect(await h.engine.taskAttachmentCount('t1'), 0);
    });
  });

  group('00 §2.2 서명 주소 (A20 ⑫, Q122 (4))', () {
    Future<String> uploaded() async {
      picker.next = png();
      return (await settleAttach(
        h.engine.attachFile('t1', picker, PickKind.any),
      )).attachmentId!;
    }

    test(
      'attachmentSignedUrlReuseMs − 1ms 에는 같은 주소를 재사용하고, +1ms 에는 새로 받는다',
      () async {
        final id = await uploaded();
        final first = await h.engine.signedAttachmentUri(id);
        expect(first, isNotNull);
        expect(h.remote.signedPaths, hasLength(1));
        h.clock.advance(
          const Duration(milliseconds: attachmentSignedUrlReuseMs - 1),
        );
        expect(
          h.engine.cachedAttachmentUri(id),
          first,
          reason: '동기 조회 — 웹 클릭 안에서 await 없이 열려면 필요하다',
        );
        expect(await h.engine.signedAttachmentUri(id), first);
        expect(h.remote.signedPaths, hasLength(1));
        h.clock.advance(const Duration(milliseconds: 2));
        expect(h.engine.cachedAttachmentUri(id), isNull);
        final second = await h.engine.signedAttachmentUri(id);
        expect(second, isNot(first));
        expect(h.remote.signedPaths, hasLength(2));
      },
    );

    test(
      '같은 첨부의 서명 요청이 받는 중이면 요청을 새로 보내지 않고 같은 결과를 받는다 (pointerdown 과 click 이 잇달아)',
      () async {
        final id = await uploaded();
        final first = h.engine.signedAttachmentUri(id);
        final second = h.engine.signedAttachmentUri(id);
        expect(await first, isNotNull);
        expect(await second, await first);
        expect(h.remote.signedPaths, hasLength(1));
      },
    );

    test('서명 시간(초)은 정책 상수로 요청한다 — 열기 포트는 서명 주소 하나만 받는다', () async {
      final id = await uploaded();
      final opener = FakeLinkOpener();
      expect(await h.engine.openAttachment(id, opener), isTrue);
      expect(
        opener.opened.single.path,
        contains('/storage/v1/object/sign/attachments/user-a/t1/$id'),
      );
      // 미리 받은 주소가 있으면 서명 요청 없이 곧바로 연다.
      expect(await h.engine.openAttachment(id, opener), isTrue);
      expect(h.remote.signedPaths, hasLength(1));
      expect(opener.opened, hasLength(2));
    });

    test(
      '서명이 실패하면(객체 없음·네트워크) 열지 않고 false 다 — 열 수 없는 행(고아)도 앱이 멀쩡하다 (A25)',
      () async {
        h.remote.addAttachment(
          'orphan',
          't1',
          withObject: false,
          createdAt: '2026-11-01T00:00:00.000000Z',
        );
        await h.engine.pull();
        await h.engine.idle();
        final opener = FakeLinkOpener();
        expect(await h.engine.openAttachment('orphan', opener), isFalse);
        expect(opener.opened, isEmpty);
        final id = await uploaded();
        h.remote.signErrors.add(const RemoteException.network());
        expect(await h.engine.openAttachment(id, opener), isFalse);
        expect(opener.opened, isEmpty);
      },
    );

    test('열기 포트가 false 를 돌려주면 false 다 (안내는 화면이 한다)', () async {
      final id = await uploaded();
      final opener = FakeLinkOpener()..result = false;
      expect(await h.engine.openAttachment(id, opener), isFalse);
    });

    test('상세를 닫으면(discardAttachmentUris) 보관한 주소를 버린다', () async {
      final id = await uploaded();
      await h.engine.signedAttachmentUri(id);
      h.engine.discardAttachmentUris('t1');
      expect(h.engine.cachedAttachmentUri(id), isNull);
    });
  });
}
