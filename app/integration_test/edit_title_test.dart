// 안드로이드 수정 흐름 통합 테스트 (ITEM-107, B-flutter §5.2, sync-contract §1.2, 3B 계약 단계 5).
// 제목은 행 → 상세 → `상세 제목` 칸으로 고치고 뒤로가기로 닫는다 (4B-1 단계 8, Q101).
//
// 실행은 `app/tool/run_integration_test.sh` 로만 한다(H9: 계정 값은 저장소 밖 임시 파일로 넘기고 빌드 직후 지운다).
// 판정 근거가 아니다 — 비행기 모드·강제 종료가 필요한 검사(B12~B14)는 평가자가 adb 로 한다.
// 계정 값은 칸에 넣기만 하고 찍지 않는다.
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:todo_app/data/local/drift_local_store.dart';
import 'package:todo_app/data/local/open_database.dart';
import 'package:todo_app/main.dart' as app;

const String _email = String.fromEnvironment('TEST_EMAIL');
const String _password = String.fromEnvironment('TEST_PASSWORD');

/// 화면을 펌프하며 [found] 가 참이 될 때까지 기다린다(실제 시간, 서버·DB 가 끼므로).
Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() found, {
  Duration timeout = const Duration(seconds: 30),
}) async {
  final end = DateTime.now().add(timeout);
  while (!found()) {
    if (DateTime.now().isAfter(end)) {
      throw TestFailure('기다린 화면이 $timeout 안에 나오지 않았다');
    }
    await tester.pump(const Duration(milliseconds: 100));
  }
}

bool _has(String label) => find.bySemanticsLabel(label).evaluate().isNotEmpty;

Finder _field(String label) => find.descendant(
  of: find.bySemanticsLabel(label),
  matching: find.byType(EditableText),
);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    '00 §8.1 쓰기 B-flutter §4.3·§5.2 ITEM-107: 로그인 → 기본함 → 빠른 추가 → 상세에서 제목 수정 → 화면과 로컬 DB 에 바로 반영',
    (tester) async {
      final semanticsHandle = tester.ensureSemantics();
      driftRuntimeOptions.dontWarnAboutMultipleDatabases =
          true; // 앱 연결과 확인용 읽기 연결 둘
      await app.main();
      await _pumpUntil(tester, () => _has('이메일로 로그인') || _has('받은편지함 화면'));

      // 4A-1 로그인 흐름(Q81): 첫 화면 → 이메일 + 「다음」 → 비밀번호 + 「로그인 버튼」.
      if (_has('이메일로 로그인')) {
        expect(_email, isNotEmpty, reason: '실행 스크립트가 계정 값을 넘겨야 한다');
        await tester.tap(find.bySemanticsLabel('이메일로 로그인'));
        await _pumpUntil(tester, () => _has('로그인 이메일'));
        await tester.enterText(_field('로그인 이메일'), _email);
        await tester.pump();
        await tester.tap(find.bySemanticsLabel('다음'));
        await _pumpUntil(tester, () => _has('로그인 비밀번호'));
        await tester.enterText(_field('로그인 비밀번호'), _password);
        await tester.pump();
        await tester.tap(find.bySemanticsLabel('로그인 버튼'));
      }
      await _pumpUntil(tester, () => _has('받은편지함 화면') && _has('빠른 추가 열기'));
      await _pumpUntil(tester, () => find.text('불러오는 중…').evaluate().isEmpty);

      final userId = Supabase.instance.client.auth.currentUser!.id;
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final title = '3B-it-$stamp';
      final edited = '3B-it-$stamp-고침';
      final local = DriftLocalStore(openAppDatabase(userId));
      String? taskId;
      try {
        // 4A-1: 「+」 로 빠른 추가를 연 뒤 칸에 쓰고 보낸다. 창은 열려 있으므로 바깥을 눌러 닫고 목록의 행을 만진다.
        await tester.tap(find.bySemanticsLabel('빠른 추가 열기'));
        await _pumpUntil(tester, () => _has('새 할 일 제목'));
        await tester.enterText(_field('새 할 일 제목'), title);
        await tester.tap(find.bySemanticsLabel('할 일 추가'));
        await _pumpUntil(tester, () => _has('$title 열기'));
        await tester.tapAt(const Offset(4, 4));
        await _pumpUntil(tester, () => !_has('새 할 일 제목'));

        await tester.tap(find.bySemanticsLabel('$title 열기'));
        await _pumpUntil(tester, () => _has('상세 제목'));
        await tester.enterText(_field('상세 제목'), edited);
        // 좁은 화면의 상세는 아래 시트라 닫기 단추가 없다. 뒤로가기로 닫으면 예약된 저장이 바로 나간다.
        await tester.binding.handlePopRoute();

        // 화면: 서버를 기다리지 않고 새 제목이 보인다(로컬 DB 우선).
        await _pumpUntil(
          tester,
          () => _has(edited) && !_has(title),
          timeout: const Duration(seconds: 3),
        );
        // 로컬 DB: 같은 파일을 읽는 두 번째 연결로 확인한다.
        final rows = await local.allRows('tasks');
        final row = rows.firstWhere((r) => r['title'] == edited);
        taskId = row['id']! as String;
        expect(rows.where((r) => r['title'] == title), isEmpty);
      } finally {
        // 검사 데이터 정리: R6 purge_tasks(p_skip_trash). 서버에 아직 없으면 아무 일도 없다.
        final ids = [
          for (final r in await local.allRows('tasks'))
            if ((r['title'] as String? ?? '').startsWith('3B-it-$stamp'))
              r['id']! as String,
          ?taskId,
        ];
        await local.close();
        if (ids.isNotEmpty) {
          // 보내기가 끝날 시간을 조금 준 뒤 지운다(대기열에 남은 넣기가 지운 뒤 다시 만들지 않게). 실시간 바인딩이라 실제로 기다린다.
          await Future<void>.delayed(const Duration(seconds: 3));
          await Supabase.instance.client.rpc<Object?>(
            'purge_tasks',
            params: {
              'p_task_ids': ids.toSet().toList(),
              'p_empty_trash': false,
              'p_empty_task_only': false,
              'p_skip_trash': true,
            },
          );
        }
        semanticsHandle.dispose();
      }
    },
  );
}
