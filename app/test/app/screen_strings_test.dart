import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/screen_strings.dart' as str;
import 'package:todo_app/core/rules/policies/policies.dart';

void main() {
  group('§5.11.12 4A-2 화면 문구 바탕 (계약 2장 단계 0)', () {
    test(
      '§5.11.12 원본 캡처 `21b` 설명은 큰따옴표(U+201C·U+201D)이고 보관 확인 설명은 spec 글자 그대로(곧은 작은따옴표, 끝 마침표 없음)',
      () {
        expect(
          str.smartOptionGuide,
          '“모두”, “오늘”, “내일”, “최근 7일”과 같은 스마트 목록에 표시할 작업을 선택하세요.',
        );
        expect(str.archiveConfirmGuide.contains("'모두'"), isTrue);
        expect(str.archiveConfirmGuide.endsWith('.'), isFalse);
        expect(str.archiveInboxNotice, '기본 목록은 보관할 수 없습니다');
      },
    );

    test(
      '§4.5 D-24 우선순위 묶음 이름은 높음·중간·낮음·없음이고 키가 priorityColors 와 같다 (값 5·3·1·0)',
      () {
        expect(str.priorityGroupNames, {5: '높음', 3: '중간', 1: '낮음', 0: '없음'});
        expect(str.priorityGroupNames.keys, priorityColors.keys);
      },
    );

    test('§5.11.9 정렬·그룹 칩 이름은 캡처 `09b` 글자 그대로이고 「우선 순위」는 띄어 쓴다', () {
      expect(
        [
          str.chipCustom,
          str.chipDate,
          str.chipCreated,
          str.chipModified,
          str.chipTitle,
          str.chipTag,
          str.chipPriority,
          str.chipNone,
        ],
        ['사용자 설정', '날짜', '작성 날짜', '수정된 날짜', '제목', '태그', '우선 순위', '없음'],
      );
      expect(str.sortPanelGroupTitle, '그룹화하기');
      expect(str.sortPanelSortTitle, '정렬');
    });

    test('§5.11.2 `05-next7` 머리글은 「{요일}, 오늘」·「{요일}, 내일」', () {
      expect(str.groupHeaderToday('수'), '수, 오늘');
      expect(str.groupHeaderTomorrow('목'), '목, 내일');
    });

    test('§5.11.6 접근성 이름 꼴 (계약 3장)', () {
      expect(str.a11yTaskComplete('장보기'), '장보기 완료');
      expect(str.a11yTaskUncomplete('장보기'), '장보기 완료 해제');
      expect(str.a11yHeaderCollapse('수, 오늘'), '수, 오늘 접기');
      expect(str.a11yHeaderExpand('수, 오늘'), '수, 오늘 펼치기');
      expect(str.a11yColorChip('빨강'), '색상 빨강');
      expect(str.a11yGroupChip('날짜'), '그룹 날짜');
      expect(str.a11ySortChip('날짜'), '정렬 날짜');
    });

    test('§5.11.6 완료 안내 본문은 정책 상수 한 곳에 있고 단추만 여기에 있다 (한 값은 한 곳)', () {
      expect(taskCompletedNoticeText, '작업이 완료되었습니다.');
      expect(str.undoButton, '되돌리기');
    });
    test('§5.11.2 [확인: 원본 화면 05-next7] 요일은 한 글자(2026-12-10 은 목요일 → 「목」), 행 날짜 글자는 「오늘」·「내일」·「12월 12일」', () {
      expect(str.weekdayShortNames, ['월', '화', '수', '목', '금', '토', '일']);
      expect(str.weekdayShortName(DateTime.utc(2026, 12, 10).weekday), '목');
      expect(str.weekdayShortName(DateTime.utc(2026, 12, 9).weekday), '수', reason: '캡처 05-next7 의 「수, 오늘」');
      expect([str.rowDateToday, str.rowDateTomorrow, str.rowDateOther(12, 12)], ['오늘', '내일', '12월 12일']);
      expect(str.groupHeaderToday(str.weekdayShortName(3)), '수, 오늘');
    });
  });
}
