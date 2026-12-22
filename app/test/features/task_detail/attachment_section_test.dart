import 'dart:async';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/features/task_detail/attachment_section.dart';

import '../../support/app_harness.dart';
import '../../support/attach_steps.dart';
import '../../support/detail_steps.dart';

/// 첨부 칸 (spec §5.8, ITEM-154 step 2, 4B-3 단계 5, A25·A32): 줄 = 종류 아이콘 + 이름(최대 두 줄) + 크기, 줄 전체가 열기 단추,
/// 올리는 중 줄은 단추가 아니다. 모양은 캡처가 없다 `[임시, Q129]` — 여기서는 있고 없음·위치·이름·동작만 본다.
void main() {
  Future<AppTestBed> open(
    WidgetTester tester, {
    bool pro = true,
    Size size = const Size(500, 900),
    void Function(AppTestBed bed)? seed,
    String title = '장보기',
  }) async {
    final bed = await openAttachApp(tester, pro: pro, size: size, seed: seed);
    await openRow(tester, title);
    return bed;
  }

  group('§5.8 칸이 있고 없음·위치', () {
    testWidgets('§5.8 첨부가 하나도 없고 올리는 중도 없으면 칸을 그리지 않는다 (「첨부 목록」 묶음 없음)', (
      tester,
    ) async {
      final bed = await open(tester);
      expect(find.byType(AttachmentSection), findsNothing);
      expect(semantics('첨부 목록'), findsNothing);
      await closeApp(tester, bed);
    });

    testWidgets('§5.8 줄은 「첨부 {이름}」 단추이고 크기 글자가 있다 (올린 순서, 삭제 표시 행은 없다)', (
      tester,
    ) async {
      final bed = await open(
        tester,
        seed: (b) => b.harness.remote
          ..addAttachment(
            'a2',
            't1',
            fileName: 'second.pdf',
            mimeType: 'application/pdf',
            size: 1536,
            createdAt: '2026-11-10T08:00:00.000000+00:00',
          )
          ..addAttachment(
            'a1',
            't1',
            fileName: 'first.png',
            size: 12,
            createdAt: '2026-11-10T07:00:00.000000+00:00',
          )
          ..addAttachment(
            'a3',
            't1',
            fileName: 'gone.png',
            createdAt: '2026-11-10T06:00:00.000000+00:00',
            deletedAt: '2026-11-10T06:30:00.000000+00:00',
          )
          ..addAttachment('a4', 't2', fileName: 'other-task.png'),
      );
      expect(semantics('첨부 목록'), findsOneWidget);
      expect(semantics('첨부 first.png'), findsOneWidget);
      expect(semantics('첨부 second.pdf'), findsOneWidget);
      expect(semantics('첨부 gone.png'), findsNothing);
      expect(semantics('첨부 other-task.png'), findsNothing);
      expect(find.text('12 B'), findsOneWidget);
      expect(find.text('1.5 KB'), findsOneWidget);
      expect(
        tester.getRect(semantics('첨부 first.png')).top,
        lessThan(tester.getRect(semantics('첨부 second.pdf')).top),
      );
      expect(
        tester.getSemantics(semantics('첨부 first.png')).flagsCollection.isButton,
        isTrue,
      );
      // 종류 아이콘: 이미지와 그 밖이 다르다.
      expect(find.byIcon(Icons.image_outlined), findsOneWidget);
      expect(find.byIcon(Icons.insert_drive_file_outlined), findsOneWidget);
      await closeApp(tester, bed);
    });

    testWidgets('§5.8 칸은 본문·체크리스트 아래 태그 줄 바로 위에 있다 (캡처 24 의 위치 [추정])', (
      tester,
    ) async {
      final bed = await open(
        tester,
        seed: (b) {
          b.harness.remote.addAttachment('a1', 't1', fileName: 'pos.png');
          b.harness.remote.tables['tasks']!.firstWhere(
            (t) => t['id'] == 't1',
          )['tags'] = [
            '집',
          ];
        },
      );
      final body = tester.getRect(find.byType(TextField).last);
      final line = tester.getRect(semantics('첨부 pos.png'));
      final tag = tester.getRect(find.text('집'));
      expect(line.top, greaterThan(body.bottom));
      expect(line.bottom, lessThan(tag.top));
      await closeApp(tester, bed);
    });

    testWidgets('§5.8 긴 파일 이름(80자)은 두 줄 안에서 말줄임이고 가로로 넘치지 않는다', (tester) async {
      final longName = '${'가' * 76}.pdf';
      final bed = await open(
        tester,
        seed: (b) => b.harness.remote.addAttachment(
          'a1',
          't1',
          fileName: longName,
          mimeType: 'application/pdf',
        ),
      );
      final text = tester.widget<Text>(find.text(longName));
      expect(text.maxLines, 2);
      expect(text.overflow, TextOverflow.ellipsis);
      expect(tester.takeException(), isNull);
      await closeApp(tester, bed);
    });
  });

  group('§5.8 열기 (ITEM-154 step 2, A24·A25)', () {
    testWidgets('§5.8 줄을 누르면 서명 주소를 받아 열기 포트로 한 번 연다 (두 번째 누름은 미리 받은 주소를 쓴다)', (
      tester,
    ) async {
      final bed = await open(
        tester,
        seed: (b) =>
            b.harness.remote.addAttachment('a1', 't1', fileName: 'open.png'),
      );
      await tapSettled(tester, semantics('첨부 open.png'));
      expect(bed.linkOpener.opened, hasLength(1));
      expect(
        bed.linkOpener.opened.single.path,
        contains('/storage/v1/object/sign/attachments/user-a/t1/a1'),
      );
      expect(bed.harness.remote.signedPaths, hasLength(1));
      await tapSettled(tester, semantics('첨부 open.png'));
      expect(bed.linkOpener.opened, hasLength(2));
      expect(
        bed.harness.remote.signedPaths,
        hasLength(1),
        reason: '재사용 시간 안에는 서명을 다시 받지 않는다',
      );
      expect(find.text('파일을 열 수 없습니다.'), findsNothing);
      await closeApp(tester, bed);
    });

    testWidgets(
      '§5.8 포인터가 눌리면 서명 요청이 1건 나가고 이어지는 클릭은 새 요청 없이 연다 (웹 미리 받기, A24 (4))',
      (tester) async {
        final bed = await open(
          tester,
          seed: (b) =>
              b.harness.remote.addAttachment('a1', 't1', fileName: 'pre.png'),
        );
        final center = tester.getCenter(semantics('첨부 pre.png'));
        final gesture = await tester.startGesture(center);
        await settle(tester);
        expect(
          bed.harness.remote.signedPaths,
          hasLength(1),
          reason: 'pointerdown 에서 미리 받는다',
        );
        expect(bed.linkOpener.opened, isEmpty);
        await gesture.up();
        await settle(tester);
        expect(bed.linkOpener.opened, hasLength(1));
        expect(
          bed.harness.remote.signedPaths,
          hasLength(1),
          reason: '서명 요청 총 1',
        );
        await closeApp(tester, bed);
      },
    );

    testWidgets('§5.8 객체가 없는 행(고아)을 누르면 안내가 뜨고 아무것도 열리지 않으며 칸은 그대로다 (A25)', (
      tester,
    ) async {
      final bed = await open(
        tester,
        seed: (b) => b.harness.remote.addAttachment(
          'a1',
          't1',
          fileName: 'orphan.png',
          withObject: false,
        ),
      );
      await tapSettled(tester, semantics('첨부 orphan.png'));
      expect(find.text('파일을 열 수 없습니다.'), findsOneWidget);
      expect(bed.linkOpener.opened, isEmpty);
      expect(semantics('첨부 orphan.png'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 6));
      await closeApp(tester, bed);
    });

    testWidgets('§5.8 열기 포트가 false 를 돌려주면(열 앱 없음) 안내가 뜬다', (tester) async {
      final bed = await open(
        tester,
        seed: (b) =>
            b.harness.remote.addAttachment('a1', 't1', fileName: 'noapp.png'),
      );
      bed.linkOpener.result = false;
      await tapSettled(tester, semantics('첨부 noapp.png'));
      expect(find.text('파일을 열 수 없습니다.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
      await closeApp(tester, bed);
    });
  });

  group('§5.8 올리는 중 줄 (R11, A22 (1))', () {
    testWidgets(
      '§5.8 올리는 중에는 줄이 하나뿐이고 단추가 아니며 「올리는 중…」이 보인다, 끝나면 열기 줄 하나로 바뀐다',
      (tester) async {
        final bed = await open(tester);
        final gate = bed.harness.remote.uploadGate = Completer<void>();
        bed.filePicker.next = bed.filePicker.file(
          'slow.png',
          bytes: Uint8List(8),
        );
        await tapSettled(tester, semantics('첨부 추가'));
        await tapSettled(tester, semantics('파일'));
        expect(semantics('첨부 slow.png 올리는 중'), findsOneWidget);
        expect(
          semantics('첨부 slow.png'),
          findsNothing,
          reason: '같은 첨부가 줄 둘로 보이지 않는다',
        );
        expect(find.text('올리는 중…'), findsOneWidget);
        expect(
          tester
              .getSemantics(semantics('첨부 slow.png 올리는 중'))
              .flagsCollection
              .isButton,
          isFalse,
        );
        gate.complete();
        await letUploadFinish(tester);
        expect(semantics('첨부 slow.png 올리는 중'), findsNothing);
        expect(semantics('첨부 slow.png'), findsOneWidget);
        expect(find.text('올리는 중…'), findsNothing);
        await closeApp(tester, bed);
      },
    );

    testWidgets(
      '§5.8 올리기가 실패하면 먼저 받아 둔 행이 끝난 첨부로 보이지 않는다 (로컬에서 지운 것이 화면에 늦게 전해져도)',
      (tester) async {
        final store = _SlowWatchStore();
        final bed = await openAttachApp(tester, pro: true, store: store);
        await openRow(tester, '장보기');
        final remote = bed.harness.remote;
        final gate = remote.uploadGate = Completer<void>();
        remote.uploadErrors.add(const RemoteException.network('abort'));
        bed.filePicker.next = bed.filePicker.file(
          'fail.png',
          bytes: Uint8List(8),
        );
        await tapSettled(tester, semantics('첨부 추가'));
        await tapSettled(tester, semantics('파일'));
        // 행은 객체보다 먼저 서버에 들어가므로, 올리는 동안 당겨오기·실시간이 로컬에 넣을 수 있다.
        await tester.runAsync(() => bed.harness.engine.pull());
        await settle(tester);
        expect(await store.allRows('attachments'), hasLength(1));
        expect(semantics('첨부 fail.png 올리는 중'), findsOneWidget);
        // 로컬 DB 의 알림이 화면에 늦게 닿는다 (웹의 작업자 스레드).
        final held = store.gate = Completer<void>();
        gate.complete();
        await letUploadFinish(tester);
        expect(await store.allRows('attachments'), isEmpty);
        expect(semantics('첨부 fail.png 올리는 중'), findsNothing);
        expect(
          semantics('첨부 fail.png'),
          findsNothing,
          reason: '실패한 첨부가 열 수 있는 줄로 잠깐이라도 보이면 안 된다',
        );
        held.complete();
        await settle(tester);
        expect(semantics('첨부 fail.png'), findsNothing);
        await tester.pump(const Duration(seconds: 6));
        await closeApp(tester, bed);
      },
    );
  });
}

/// `attachments` 지켜보기의 전달을 [gate] 가 풀릴 때까지 붙잡는 저장소.
class _SlowWatchStore extends DriftLocalStore {
  _SlowWatchStore() : super(AppDatabase(NativeDatabase.memory()));

  Completer<void>? gate;

  @override
  Stream<List<JsonRow>> watchRows(String table) =>
      super.watchRows(table).asyncMap((rows) async {
        if (table == 'attachments') {
          await gate?.future;
        }
        return rows;
      });
}
