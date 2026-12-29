import 'dart:ui' show SemanticsRole;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app_theme.dart';
import 'package:todo_app/features/task_list/task_row.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/menu_steps.dart';
import '../../support/rows.dart';

/// 상세의 팝업·창 다섯 개의 모양 (원본 캡처 `16`·`17`·`17b`·`18`·`19`, 4B-1 계약 A29, 2026-12-13 사람 결정).
/// 픽셀이 아니라 배치 관계(어디에 뜨는가, 아이콘이 어느 쪽인가, 바탕색)를 본다.
void main() {
  Future<void> tapAt(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
  }

  Finder inside(Finder of, Finder matching) =>
      find.descendant(of: of, matching: matching);

  Finder iconOf(String name, IconData icon) =>
      inside(semantics(name), find.byIcon(icon));

  Rect textRect(WidgetTester tester, String name, String text) =>
      tester.getRect(inside(semantics(name), find.text(text)));

  Color? boxColor(WidgetTester tester, String key) {
    final box = tester.widget<Container>(find.byKey(Key(key)));
    return box.color ?? (box.decoration as BoxDecoration?)?.color;
  }

  void seedLists(AppTestBed bed) {
    bed.harness.remote.tables['list_groups']!.add(
      tableRow(
        'list_groups',
        'g1',
        changedAt: '2026-11-10T08:00:03.000000+00:00',
        extra: {'name': 'Project'},
      ),
    );
    bed.harness.remote
      ..addList(listRow('l1', 'Personal', sortOrder: 1))
      ..addList(listRow('l2', 'Work', groupId: 'g1', sortOrder: 2));
  }

  void seedTags(AppTestBed bed) {
    for (final (id, name) in [('t-a', 'home'), ('t-b', 'important')]) {
      bed.harness.remote.tables['tags']!.add(
        tableRow(
          'tags',
          id,
          changedAt: '2026-11-10T08:00:04.000000+00:00',
          extra: {'name': name},
        ),
      );
    }
  }

  group('⋮ 메뉴 (캡처 19)', () {
    for (final size in const [Size(411, 840), Size(1400, 900)]) {
      testWidgets(
        '§5.11.11 폭 ${size.width.toInt()}: 화면 아래에서 올라오는 시트에 위 타일 줄(상단 고정)과 아래 카드 목록이 있다',
        (tester) async {
          final bed = await openChecklistApp(tester, size: size);
          await openRow(tester, '장보기');
          await tapAt(tester, semantics('상세 더보기'));

          final sheet = tester.getRect(
            find.byKey(const Key('detail-more-sheet')),
          );
          expect(sheet.bottom, size.height);
          expect(sheet.width, lessThanOrEqualTo(640));
          expect(boxColor(tester, 'detail-more-sheet'), popupSheetBackground);
          expect(boxColor(tester, 'detail-more-card'), Colors.white);

          // 타일: 아이콘이 위, 글자가 아래
          final pinIcon = tester.getRect(
            iconOf('상단 고정', Icons.vertical_align_top),
          );
          final pinText = textRect(tester, '상단 고정', '상단 고정');
          expect(pinIcon.bottom, lessThanOrEqualTo(pinText.top));
          // 목록: 타일 아래, 글자가 왼쪽이고 아이콘이 오른쪽
          final card = tester.getRect(
            find.byKey(const Key('detail-more-card')),
          );
          expect(card.top, greaterThan(pinText.bottom));
          for (final (name, icon) in [
            ('노트로 변환', Icons.sticky_note_2_outlined),
            ('첨부', Icons.attach_file),
            ('태그', Icons.sell_outlined),
          ]) {
            final label = textRect(tester, name, name);
            expect(
              tester.getRect(iconOf(name, icon)).left,
              greaterThanOrEqualTo(label.right),
            );
            expect(card.contains(label.center), isTrue, reason: name);
          }
          // 원본에는 있지만 아직 동작하지 않는 것은 줄 자체가 없다
          for (final name in ['공유', '할일 활동']) {
            expect(
              inside(
                find.byKey(const Key('detail-more-sheet')),
                find.text(name),
              ),
              findsNothing,
              reason: name,
            );
          }
          // 4B-2: 맨 아래에 별도 카드 「더 보기」가 있다 (캡처 `19`) — 위 카드와 떨어져 있다.
          final more = inside(
            find.byKey(const Key('detail-more-sheet')),
            find.text('더 보기'),
          );
          expect(more, findsOneWidget);
          final extra = tester.getRect(
            find.byKey(const Key('detail-more-extra-card')),
          );
          expect(extra.top, greaterThan(card.bottom), reason: '「더 보기」는 별도 카드');
          expect(extra.contains(tester.getCenter(more)), isTrue);
          await closeApp(tester, bed);
        },
      );
    }

    testWidgets('§4.5 ⋮ 줄은 메뉴 항목이고, 고정한 뒤에는 타일이 「상단 고정 해제」가 된다', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final bed = await openChecklistApp(tester);
      await openRow(tester, '장보기');
      await tapAt(tester, semantics('상세 더보기'));
      for (final name in ['상단 고정', '노트로 변환', '태그']) {
        expect(
          tester.getSemantics(semantics(name)).getSemanticsData().role,
          SemanticsRole.menuItem,
          reason: name,
        );
      }
      await tapAt(tester, semantics('상단 고정'));
      expect(find.byKey(const Key('detail-more-sheet')), findsNothing);
      await tapAt(tester, semantics('상세 더보기'));
      expect(semantics('상단 고정 해제'), findsOneWidget);
      handle.dispose();
      await closeApp(tester, bed);
    });
  });

  group('우선순위 팝업 (캡처 16)', () {
    testWidgets('§4.5 흰 바탕에 줄마다 색 깃발이 있고, 지금 값의 오른쪽 끝에 파란 ✓', (tester) async {
      final bed = await openChecklistApp(tester);
      await openRow(tester, '장보기');
      await tapAt(tester, semantics('우선순위'));
      for (final (step, label) in [
        (5, '높음'),
        (3, '중간'),
        (1, '낮음'),
        (0, '없음'),
      ]) {
        final name = '우선순위 $label';
        final flag = tester.widget<Icon>(
          iconOf(name, step == 0 ? Icons.outlined_flag : Icons.flag),
        );
        if (step != 0) {
          expect(flag.color, priorityColorOf(step), reason: label);
        }
        expect(
          tester
              .getRect(inside(semantics(name), find.byType(Icon)).first)
              .right,
          lessThan(textRect(tester, name, label).left),
          reason: '깃발은 글자 왼쪽',
        );
      }
      final check = tester.widget<Icon>(iconOf('우선순위 없음', Icons.check));
      expect(check.color, appPrimaryColor);
      expect(
        tester.getRect(iconOf('우선순위 없음', Icons.check)).left,
        greaterThan(textRect(tester, '우선순위 없음', '없음').right + 40),
        reason: '✓ 는 줄 오른쪽 끝',
      );
      final surface = tester.widget<Material>(
        find
            .ancestor(of: semantics('우선순위 높음'), matching: find.byType(Material))
            .first,
      );
      expect(surface.color, Colors.white);
      await closeApp(tester, bed);
    });
  });

  group('이동 창 (캡처 18)', () {
    testWidgets(
      '§5.11.11 아래 시트: 왼쪽 ×, 회색으로 채운 검색 칸, 목록 아이콘, 폴더 아래 들여쓰기, 파란 ✓',
      (tester) async {
        final bed = await openChecklistApp(
          tester,
          size: const Size(411, 840),
          seed: seedLists,
        );
        await openRow(tester, '장보기');
        await tapAt(tester, semantics('목록 이동'));

        expect(tester.getRect(find.byKey(const Key('move-sheet'))).bottom, 840);
        expect(boxColor(tester, 'move-sheet'), popupSheetBackground);
        final close = tester.getRect(semantics('이동 닫기'));
        final title = tester.getRect(find.text('이동'));
        expect(close.right, lessThanOrEqualTo(title.left));
        expect((close.center.dy - title.center.dy).abs(), lessThan(12));
        expect(boxColor(tester, 'move-search-box'), popupFieldBackground);
        expect(find.byIcon(Icons.search), findsNothing);
        expect(boxColor(tester, 'move-card'), Colors.white);

        expect(iconOf('목록 기본함', Icons.inbox_outlined), findsOneWidget);
        expect(iconOf('목록 Personal', Icons.menu), findsOneWidget);
        expect(find.byIcon(Icons.folder_outlined), findsOneWidget);
        // 메뉴와 같은 순서 (A96, `18`): 정렬 값이 앞인 폴더(0)가 Personal(1) 위에 온다.
        expect(
          tester.getRect(find.text('Project')).bottom,
          lessThan(textRect(tester, '목록 Personal', 'Personal').top),
        );
        expect(
          tester.getRect(find.text('Project')).top,
          greaterThan(textRect(tester, '목록 기본함', '기본함').bottom),
        );
        expect(
          textRect(tester, '목록 Work', 'Work').left,
          greaterThan(textRect(tester, '목록 Personal', 'Personal').left),
          reason: '폴더 안 목록은 들여쓴다',
        );
        final check = tester.widget<Icon>(iconOf('목록 기본함', Icons.check));
        expect(check.color, appPrimaryColor);
        await closeApp(tester, bed);
      },
    );
  });

  group('태그 후보 (캡처 17)', () {
    testWidgets('§4.4 후보는 입력 칸 위에 뜨는 흰 카드이고, 입력 칸은 회색으로 채워져 있다', (
      tester,
    ) async {
      final bed = await openChecklistApp(tester, seed: seedTags);
      await openRow(tester, '장보기');
      final bar = tester.getRect(semantics('태그 입력'));
      await tapAt(tester, semantics('태그 입력'));
      final field = tester.getRect(find.byKey(const Key('tag-field-box')));
      expect(boxColor(tester, 'tag-field-box'), popupFieldBackground);
      final card = tester.getRect(find.byKey(const Key('tag-candidate-card')));
      expect(boxColor(tester, 'tag-candidate-card'), Colors.white);
      expect(card.bottom, lessThanOrEqualTo(field.top));
      expect(card.width, lessThan(300), reason: '화면 폭을 채우지 않는다');
      expect(
        field.bottom,
        lessThanOrEqualTo(bar.bottom + 4),
        reason: '입력 막대 자리',
      );
      final home = textRect(tester, '태그 후보 home', 'home');
      final important = textRect(tester, '태그 후보 important', 'important');
      expect(home.bottom, lessThanOrEqualTo(important.top), reason: '한 줄에 하나');
      await closeApp(tester, bed);
    });
  });

  group('「태그 추가」 창 (캡처 17b)', () {
    testWidgets('§4.4 흰 바탕, 굵은 제목, 회색으로 채운 입력 칸, 취소·확인', (tester) async {
      final bed = await openChecklistApp(tester, seed: seedTags);
      await openRow(tester, '장보기');
      await tapAt(tester, semantics('상세 더보기'));
      await tapAt(tester, semantics('태그'));

      expect(
        tester
            .widget<Dialog>(
              find
                  .ancestor(
                    of: find.text('태그 추가'),
                    matching: find.byType(Dialog),
                  )
                  .first,
            )
            .backgroundColor,
        Colors.white,
      );
      expect(
        tester.widget<Text>(find.text('태그 추가')).style?.fontWeight,
        FontWeight.w700,
      );
      expect(
        boxColor(tester, 'tag-dialog-field-box'),
        popupDialogFieldBackground,
      );
      expect(
        iconOf('태그 선택 home', Icons.check_box_outline_blank),
        findsOneWidget,
      );
      expect(
        tester.getCenter(find.text('취소')).dx,
        lessThan(tester.getCenter(find.text('확인')).dx),
      );
      await closeApp(tester, bed);
    });
  });
}
