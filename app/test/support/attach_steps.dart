import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/local_store.dart';

import 'app_harness.dart';
import 'detail_steps.dart';

/// 첨부 화면 시험 도우미 (4B-3 단계 5): 서버 T6 를 흉내 내고(할 일당 [perTask]·하루 [perDay]) 요금제 행을 정한 채 앱을 연다.
/// 무료 기본값은 서버와 같다: 할 일당 20·하루 1. Pro 는 하루 199 로 둔다 (한 시험에서 여러 번 올린다).
Future<AppTestBed> openAttachApp(
  WidgetTester tester, {
  bool pro = false,
  int? perTask,
  int? perDay,
  Size size = const Size(500, 900),
  void Function(AppTestBed bed)? seed,
  LocalStore? store,
}) {
  return openChecklistApp(
    tester,
    store: store,
    pro: pro,
    size: size,
    seed: (bed) {
      final remote = bed.harness.remote;
      for (final row in remote.tables['plan_limits']!) {
        if (row['plan'] == 'pro') {
          row['max_uploads_per_day'] = 199;
        }
        if (row['plan'] == (pro ? 'pro' : 'free') && perTask != null) {
          row['max_attachments'] = perTask;
        }
      }
      remote.installAttachmentTriggers(
        perTask: perTask ?? 20,
        perDay: perDay ?? (pro ? 199 : 1),
      );
      seed?.call(bed);
    },
  );
}

/// 눌러서 가라앉힌다 (열리는·닫히는 전환 포함).
Future<void> tapSettled(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 500));
  await settle(tester);
}

/// 시험 본문 끝에서: 올리는 일이 끝나기를 실제 비동기로 한 번 더 기다린다.
Future<void> letUploadFinish(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await settle(tester, rounds: 10);
}
