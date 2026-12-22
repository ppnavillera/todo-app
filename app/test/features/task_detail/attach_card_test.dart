import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/platform/files/file_picker_port.dart';

import '../../support/app_harness.dart';
import '../../support/attach_steps.dart';
import '../../support/detail_steps.dart';

/// 첨부 진입과 판정 (spec §5.8, ITEM-154·155, 4B-3 단계 5, A28·A44). 📎 의 카드는 단추 위에, ⋮ 의 창은 화면 가운데에 뜨는 두 줄 「사진 선택」·「파일」이고
/// **한도·오프라인 판정이 카드·파일 선택 창보다 먼저**다 (캡처 `27`).
void main() {
  Finder clip() => semantics('첨부 추가');

  Future<AppTestBed> open(
    WidgetTester tester, {
    bool pro = false,
    int? perTask,
    int? perDay,
    Size size = const Size(500, 900),
    void Function(AppTestBed bed)? seed,
  }) async {
    final bed = await openAttachApp(
      tester,
      pro: pro,
      perTask: perTask,
      perDay: perDay,
      size: size,
      seed: seed,
    );
    await openRow(tester, '장보기');
    return bed;
  }

  Future<void> openCard(WidgetTester tester) => tapSettled(tester, clip());

  group('§5.8 첨부 카드 (캡처 23, A44)', () {
    testWidgets(
      '§5.8 📎 는 태그·모드 전환 다음 셋째 자리이고, 누르면 📎 위에 두 줄 「사진 선택」·「파일」(위 → 아래)이 뜬다',
      (tester) async {
        final bed = await open(tester);
        final tag = tester.getRect(semantics('태그 입력'));
        final mode = tester.getRect(semantics('체크리스트로 변환'));
        final button = tester.getRect(clip());
        expect(tag.left, lessThan(mode.left));
        expect(mode.left, lessThan(button.left), reason: '캡처 14b: 태그·체크리스트·📎');
        await openCard(tester);
        final photo = tester.getRect(semantics('사진 선택'));
        final file = tester.getRect(semantics('파일'));
        expect(photo.top, lessThan(file.top));
        expect(
          file.bottom,
          lessThanOrEqualTo(button.top),
          reason: '카드는 📎 위에 뜬다',
        );
        expect(find.text('사진 선택'), findsOneWidget);
        expect(find.text('파일'), findsOneWidget);
        expect(
          bed.filePicker.pickCalls,
          isEmpty,
          reason: '카드가 떠 있는 동안 파일 선택 창은 열리지 않는다',
        );
        await closeApp(tester, bed);
      },
    );

    // 자리는 캡처 `23`(1080px, 배율 2.625)처럼 **보이는 📎 그림**에서 잰다: 카드 왼쪽 254px, 카드 아래 끝 → 그림 위 끝 약 50px, 폭 523px.
    // 누름 상자는 플랫폼마다 다를 수 있어(안드로이드·데스크톱 웹) 두 플랫폼 모두에서 본다.
    const k = 2.625;

    /// `Icons.attach_file` 그림이 아이콘 상자(24 칸 격자) 안에서 차지하는 네모: 가로 7~18, 세로 1~23.
    Rect glyphRect(WidgetTester tester) {
      final box = tester.getRect(
        find.descendant(of: clip(), matching: find.byIcon(Icons.attach_file)),
      );
      final unit = box.width / 24;
      return Rect.fromLTRB(
        box.left + 7 * unit,
        box.top + unit,
        box.left + 18 * unit,
        box.top + 23 * unit,
      );
    }

    final platforms = TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.macOS,
    });

    testWidgets(
      '§5.8 A44 (5) 411×862: 카드 왼쪽 254px±16·그림 위 끝에서 50px 위·폭 523px·줄 간격 40dp (캡처 23)',
      (tester) async {
        final bed = await open(tester, size: const Size(411, 862));
        final glyph = glyphRect(tester);
        await openCard(tester);
        final photo = tester.getRect(semantics('사진 선택'));
        final file = tester.getRect(semantics('파일'));
        expect(file.top - photo.top, 40);
        final card = tester.getRect(find.byType(Material).last);
        expect(card.left * k, closeTo(254, 16), reason: '카드 $card, 그림 $glyph');
        expect((glyph.top - card.bottom) * k, closeTo(50, 1));
        expect(card.width * k, closeTo(523, 1));
        await closeApp(tester, bed);
      },
      variant: platforms,
    );

    testWidgets(
      '§5.8 A44 (5) 입력 막대의 아이콘 자리는 플랫폼과 상관없이 캡처 23 의 가운데 x 80·196·312px 다',
      (tester) async {
        final bed = await open(tester, size: const Size(411, 862));
        for (final (label, x) in const [
          ('태그 입력', 80),
          ('체크리스트로 변환', 196),
          ('첨부 추가', 312),
        ]) {
          final rect = tester.getRect(semantics(label));
          expect(rect.center.dx * k, closeTo(x, 1), reason: '$label $rect');
          expect(rect.height, 48, reason: label);
        }
        await closeApp(tester, bed);
      },
      variant: platforms,
    );

    testWidgets('§5.8 A44 (5) 넓은 폭(오른쪽 패널)에서도 카드는 같은 그림 자리에서 잰다', (
      tester,
    ) async {
      final bed = await open(tester, size: const Size(1280, 900));
      final glyph = glyphRect(tester);
      await openCard(tester);
      final card = tester.getRect(find.byType(Material).last);
      expect((glyph.center.dx - card.left) * k, closeTo(57.5, 1));
      expect((glyph.top - card.bottom) * k, closeTo(50, 1));
      await closeApp(tester, bed);
    }, variant: platforms);

    testWidgets('§5.8 「사진 선택」은 PickKind.image, 「파일」은 PickKind.any 로 고르기를 연다', (
      tester,
    ) async {
      final bed = await open(tester, pro: true);
      await openCard(tester);
      await tapSettled(tester, semantics('사진 선택'));
      expect(bed.filePicker.pickCalls, [PickKind.image]);
      await openCard(tester);
      await tapSettled(tester, semantics('파일'));
      expect(bed.filePicker.pickCalls, [PickKind.image, PickKind.any]);
      expect(find.text('첨부하지 못했습니다.'), findsNothing, reason: '취소는 아무 일도 아니다');
      await closeApp(tester, bed);
    });

    testWidgets('§5.8 카드 밖을 누르거나 Esc 를 누르면 카드만 닫히고 고르기는 열리지 않는다 (상세는 남는다)', (
      tester,
    ) async {
      final bed = await open(tester);
      await openCard(tester);
      expect(semantics('파일'), findsOneWidget);
      await tester.tapAt(const Offset(20, 300));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500));
      expect(semantics('파일'), findsNothing);
      expect(detailRoot, findsOneWidget);
      await openCard(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500));
      expect(semantics('파일'), findsNothing);
      expect(detailRoot, findsOneWidget);
      expect(bed.filePicker.pickCalls, isEmpty);
      await closeApp(tester, bed);
    });

    testWidgets('§5.8 노트에서도 ⋮ 「첨부」와 📎 가 있다 [임시, Q129]', (tester) async {
      final bed = await openAttachApp(tester);
      await openRow(tester, '메모');
      expect(clip(), findsOneWidget);
      await tapSettled(tester, semantics('상세 더보기'));
      expect(semantics('첨부'), findsOneWidget);
      await closeApp(tester, bed);
    });
  });

  group('§5.8 ⋮ 「첨부」 가운데 창 (캡처 28)', () {
    Finder dialog() => find.byKey(const Key('attach-dialog'));

    Future<void> openDialog(WidgetTester tester) async {
      await tapSettled(tester, semantics('상세 더보기'));
      await tapSettled(tester, semantics('첨부'));
    }

    Future<void> afterDismiss(WidgetTester tester) async {
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500));
      await settle(tester);
    }

    for (final (name, size) in const [
      ('좁은 폭 411', Size(411, 862)),
      ('넓은 폭 1280', Size(1280, 900)),
    ]) {
      testWidgets(
        '§5.8 $name: ⋮ → 「첨부」 는 시트를 닫고 화면 가운데에 제목·두 줄·오른쪽 아래 「취소」 창을 연다 (카드 아님)',
        (tester) async {
          final bed = await open(tester, size: size);
          await openDialog(tester);
          expect(find.byKey(const Key('detail-more-sheet')), findsNothing);
          expect(dialog(), findsOneWidget);
          final box = tester.getRect(dialog());
          expect(box.center.dx, closeTo(size.width / 2, 1));
          expect(box.center.dy, closeTo(size.height / 2, 1));
          expect(box.width, lessThanOrEqualTo(400));
          if (size.width < 500) {
            expect(box.left, closeTo(57 / 2.625, 1), reason: '캡처 28 의 좌우 여백');
          }
          final title = tester.getRect(
            find.descendant(of: dialog(), matching: find.text('첨부')),
          );
          final photo = tester.getRect(semantics('사진 선택'));
          final file = tester.getRect(semantics('파일'));
          final cancel = tester.getRect(semantics('취소'));
          expect(title.bottom, lessThanOrEqualTo(photo.top));
          expect(file.top - photo.top, closeTo(48, 0.5));
          expect(cancel.top, greaterThanOrEqualTo(file.bottom));
          expect(cancel.center.dx, greaterThan(box.center.dx));
          expect(bed.filePicker.pickCalls, isEmpty);
          await closeApp(tester, bed);
        },
      );
    }

    testWidgets(
      '§5.8 창의 「사진 선택」은 PickKind.image, 「파일」은 PickKind.any 로 고르기를 연다',
      (tester) async {
        final bed = await open(tester, pro: true);
        await openDialog(tester);
        await tapSettled(tester, semantics('사진 선택'));
        expect(dialog(), findsNothing);
        expect(bed.filePicker.pickCalls, [PickKind.image]);
        await openDialog(tester);
        await tapSettled(tester, semantics('파일'));
        expect(dialog(), findsNothing);
        expect(bed.filePicker.pickCalls, [PickKind.image, PickKind.any]);
        await closeApp(tester, bed);
      },
    );

    testWidgets('§5.8 창에서 고른 파일은 올라가고 첨부 칸에 줄이 생긴다', (tester) async {
      final bed = await open(tester);
      bed.filePicker.next = bed.filePicker.file('menu.png', size: 4);
      await openDialog(tester);
      await tapSettled(tester, semantics('파일'));
      await letUploadFinish(tester);
      expect(semantics('첨부 menu.png'), findsOneWidget);
      expect(bed.harness.remote.tables['attachments'], hasLength(1));
      await closeApp(tester, bed);
    });

    for (final (name, dismiss)
        in <(String, Future<void> Function(WidgetTester))>[
          ('「취소」', (t) => t.tap(semantics('취소'))),
          ('바깥 누름', (t) => t.tapAt(const Offset(5, 5))),
          ('Esc', (t) => t.sendKeyEvent(LogicalKeyboardKey.escape)),
          ('뒤로가기', (t) => t.binding.handlePopRoute()),
        ]) {
      testWidgets('§5.8 창을 $name 로 닫으면 아무 일도 없고 상세는 남는다', (tester) async {
        final bed = await open(tester);
        final callsBefore = bed.harness.remote.callLog.length;
        await openDialog(tester);
        expect(dialog(), findsOneWidget);
        await dismiss(tester);
        await afterDismiss(tester);
        expect(dialog(), findsNothing);
        expect(detailRoot, findsOneWidget);
        expect(bed.filePicker.pickCalls, isEmpty);
        expect(bed.harness.remote.callLog.length, callsBefore);
        await closeApp(tester, bed);
      });
    }

    testWidgets('§5.8 태그 입력 칸이 열린 채 ⋮ → 「첨부」: 창이 뜨고 닫은 뒤에도 치던 태그 글이 남는다', (
      tester,
    ) async {
      final bed = await open(tester);
      await tapSettled(tester, semantics('태그 입력'));
      expect(semantics('첨부 추가'), findsNothing, reason: '태그 칸이 열린 동안 막대는 칸이다');
      await tester.enterText(find.byType(TextField).last, '여행');
      await settle(tester);
      await openDialog(tester);
      expect(dialog(), findsOneWidget);
      await tapSettled(tester, semantics('취소'));
      expect(dialog(), findsNothing);
      expect(
        tester.widget<TextField>(find.byType(TextField).last).controller!.text,
        '여행',
      );
      await closeApp(tester, bed);
    });
  });

  group('§5.8 판정이 카드보다 먼저 (A27·A28)', () {
    testWidgets('§5.8 오프라인이면 📎·⋮ 어느 길로도 카드·고르기 없이 안내만 뜨고 서버 요청이 없다', (
      tester,
    ) async {
      final bed = await open(tester);
      bed.harness.net.online = false;
      final callsBefore = bed.harness.remote.callLog.length;
      await openCard(tester);
      expect(find.text('연결이 없어 첨부할 수 없습니다.'), findsOneWidget);
      expect(semantics('사진 선택'), findsNothing);
      await tester.pump(const Duration(seconds: 6));
      await tapSettled(tester, semantics('상세 더보기'));
      await tapSettled(tester, semantics('첨부'));
      expect(find.text('연결이 없어 첨부할 수 없습니다.'), findsOneWidget);
      expect(semantics('사진 선택'), findsNothing);
      expect(find.byKey(const Key('attach-dialog')), findsNothing);
      expect(bed.filePicker.pickCalls, isEmpty);
      expect(bed.harness.remote.callLog.length, callsBefore);
      await tester.pump(const Duration(seconds: 6));
      await closeApp(tester, bed);
    });

    testWidgets(
      '§5.8 무료 하루 한도에 닿으면 카드·고르기 없이 원본 문구 「…0개의… (일일 첨부 파일 제한: 1개)」 가 뜬다 (A28)',
      (tester) async {
        final bed = await open(
          tester,
          seed: (b) => b.harness.remote.addAttachment(
            'old',
            't2',
            createdAt: '2026-11-10T07:00:00.000000+00:00',
          ),
        );
        await bed.harness.engine.pull();
        await settle(tester);
        await openCard(tester);
        expect(
          find.text('죄송합니다, 오늘은 0개의 첨부 파일을 더 업로드할 수 있습니다 (일일 첨부 파일 제한: 1개)'),
          findsOneWidget,
        );
        expect(semantics('사진 선택'), findsNothing);
        await tester.pump(const Duration(seconds: 6));
        await tapSettled(tester, semantics('상세 더보기'));
        await tapSettled(tester, semantics('첨부'));
        expect(semantics('사진 선택'), findsNothing);
        expect(find.byKey(const Key('attach-dialog')), findsNothing);
        expect(bed.filePicker.pickCalls, isEmpty);
        await tester.pump(const Duration(seconds: 6));
        await closeApp(tester, bed);
      },
    );

    testWidgets(
      '§5.8 할 일의 첨부가 가득이면 카드 없이 「…첨부파일의 개수가 이미 초과되었습니다.」 가 뜬다 (A30)',
      (tester) async {
        final bed = await open(
          tester,
          pro: true,
          perTask: 2,
          seed: (b) => b.harness.remote
            ..addAttachment(
              'a1',
              't1',
              fileName: 'one.png',
              createdAt: '2026-11-09T07:00:00.000000+00:00',
            )
            ..addAttachment(
              'a2',
              't1',
              fileName: 'two.png',
              createdAt: '2026-11-09T08:00:00.000000+00:00',
            ),
        );
        await openCard(tester);
        expect(
          find.text('죄송합니다. 해당 할 일의 첨부파일의 개수가 이미 초과되었습니다.'),
          findsOneWidget,
        );
        expect(semantics('사진 선택'), findsNothing);
        expect(bed.filePicker.pickCalls, isEmpty);
        await tester.pump(const Duration(seconds: 6));
        await closeApp(tester, bed);
      },
    );
  });

  group('§5.8 고른 뒤 (A22·A27)', () {
    testWidgets('§5.8 파일을 고르면 첨부 칸에 줄 「첨부 {이름}」이 생기고 서버에 행과 객체가 있다', (
      tester,
    ) async {
      final bed = await open(tester);
      bed.filePicker.next = bed.filePicker.file(
        'harness.png',
        bytes: Uint8List(2048),
      );
      await openCard(tester);
      await tapSettled(tester, semantics('파일'));
      await letUploadFinish(tester);
      expect(semantics('첨부 harness.png'), findsOneWidget);
      expect(find.text('2.0 KB'), findsOneWidget);
      expect(bed.harness.remote.tables['attachments'], hasLength(1));
      expect(bed.harness.remote.storage, hasLength(1));
      expect(find.text('첨부하지 못했습니다.'), findsNothing);
      await closeApp(tester, bed);
    });

    testWidgets('§5.8 한도(10 MiB)보다 1바이트 큰 파일은 안내만 뜨고 올리기 요청이 없다 (A27 (3))', (
      tester,
    ) async {
      final bed = await open(tester);
      bed.filePicker.next = bed.filePicker.file(
        'big.bin',
        size: 10 * 1024 * 1024 + 1,
      );
      await openCard(tester);
      await tapSettled(tester, semantics('파일'));
      await letUploadFinish(tester);
      expect(find.text('파일이 너무 큽니다. 최대 10MB 까지 첨부할 수 있습니다.'), findsOneWidget);
      expect(bed.harness.remote.uploadAttempts, isEmpty);
      expect(bed.harness.remote.tables['attachments'], isEmpty);
      await tester.pump(const Duration(seconds: 6));
      await closeApp(tester, bed);
    });

    testWidgets('§5.8 파일을 읽지 못하면 「파일을 읽지 못했습니다.」 안내만 뜬다', (tester) async {
      final bed = await open(tester);
      bed.filePicker.pickError = const FilePickException('x');
      await openCard(tester);
      await tapSettled(tester, semantics('파일'));
      await letUploadFinish(tester);
      expect(find.text('파일을 읽지 못했습니다.'), findsOneWidget);
      expect(bed.harness.remote.tables['attachments'], isEmpty);
      await tester.pump(const Duration(seconds: 6));
      await closeApp(tester, bed);
    });

    testWidgets('§5.8 올리기가 실패하면 「첨부하지 못했습니다.」 가 뜨고 칸에 줄이 남지 않는다 (A26)', (
      tester,
    ) async {
      final bed = await open(tester);
      bed.harness.remote.uploadErrors.add(
        const RemoteException(status: 500, message: 'STORAGE_ERROR'),
      );
      bed.filePicker.next = bed.filePicker.file('fail.png', size: 4);
      await openCard(tester);
      await tapSettled(tester, semantics('파일'));
      await letUploadFinish(tester);
      expect(find.text('첨부하지 못했습니다.'), findsOneWidget);
      expect(semantics('첨부 fail.png'), findsNothing);
      expect(semantics('첨부 fail.png 올리는 중'), findsNothing);
      await tester.pump(const Duration(seconds: 6));
      await closeApp(tester, bed);
    });
  });
}
