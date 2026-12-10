import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/sort_choices.dart';
import 'package:todo_app/core/rules/list_rules/sort_group.dart';

void main() {
  group('§5.11.9 [확인: 원본 화면] 일반 목록의 그룹 6·정렬 7 (09b-sort-panel)', () {
    test('§5.11.9 일반 목록 그룹 칩 6개: 사용자 설정·날짜·작성 날짜·태그·우선 순위·없음', () {
      expect(groupChoicesFor(SortViewKind.list), [
        SortKey.customOrder,
        SortKey.dueDate,
        SortKey.createdAt,
        SortKey.tag,
        SortKey.priority,
        SortKey.none,
      ]);
    });

    test('§5.11.9 일반 목록 정렬 칩 7개: 사용자 설정·날짜·작성 날짜·수정된 날짜·제목·태그·우선 순위', () {
      expect(sortChoicesFor(SortViewKind.list), [
        SortKey.customOrder,
        SortKey.dueDate,
        SortKey.createdAt,
        SortKey.modifiedAt,
        SortKey.title,
        SortKey.tag,
        SortKey.priority,
      ]);
    });
  });

  group('§5.11.9 [확인] 특수 보기 기본 묶음, [추정] 태그·폴더 보기', () {
    test('§5.11.9 특수 묶음 그룹 = 없음·우선순위·태그·날짜(마감일)·목록, 생성·수정 시각은 설정이 꺼져 있으면 없다', () {
      expect(groupChoicesFor(SortViewKind.special), [
        SortKey.none,
        SortKey.priority,
        SortKey.tag,
        SortKey.dueDate,
        SortKey.list,
      ]);
    });

    test('§5.11.9 특수 묶음 정렬 = 우선순위·태그·사전순(제목)·날짜, 사용자 지정 순서는 없다', () {
      final sorts = sortChoicesFor(SortViewKind.special);
      expect(sorts, [SortKey.priority, SortKey.tag, SortKey.title, SortKey.dueDate]);
      expect(sorts, isNot(contains(SortKey.customOrder)));
    });

    test('Q45 생성·수정 시각 설정이 켜지면 두 묶음에 작성·수정 날짜가 더해진다', () {
      expect(groupChoicesFor(SortViewKind.special, creationModifiedEnabled: true), containsAll([SortKey.createdAt, SortKey.modifiedAt]));
      expect(sortChoicesFor(SortViewKind.special, creationModifiedEnabled: true), containsAll([SortKey.createdAt, SortKey.modifiedAt]));
    });

    test('Q95 (3) 태그·폴더 보기의 선택지는 특수 묶음과 같다 [추정]', () {
      expect(groupChoicesFor(SortViewKind.tagOrFolder), groupChoicesFor(SortViewKind.special));
      expect(sortChoicesFor(SortViewKind.tagOrFolder), sortChoicesFor(SortViewKind.special));
    });

    test('Q95 (3) 보기별 기본값: 오늘·전체·내일 = 그룹 없음·정렬 우선순위, 다음 7일 = 그룹 날짜, 태그·폴더 = 그룹 목록', () {
      expect(specialViewDefaultsOf('today').group, SortKey.none);
      expect(specialViewDefaultsOf('all').group, SortKey.none);
      expect(specialViewDefaultsOf('tomorrow').group, SortKey.none);
      expect(specialViewDefaultsOf('week').group, SortKey.dueDate);
      expect(specialViewDefaultsOf('tag').group, SortKey.list);
      expect(specialViewDefaultsOf('group').group, SortKey.list);
      for (final k in ['today', 'all', 'tomorrow', 'week', 'tag', 'group']) {
        expect(specialViewDefaultsOf(k).sort, const SortSelection(SortKey.priority, descending: true), reason: k);
      }
    });
  });

  group('§5.11.9 K3 방향 칩: 우선 순위·날짜·제목에만 있다 [확인: 원본 문자열]', () {
    test('K3 방향이 있는 정렬 칩은 우선 순위·날짜·제목 셋뿐이다', () {
      for (final key in SortKey.values) {
        expect(
          sortChipHasDirection(key),
          const {SortKey.priority, SortKey.dueDate, SortKey.title}.contains(key),
          reason: key.name,
        );
      }
    });

    test('K3 기본 방향: 우선 순위 내림, 날짜·제목 오름', () {
      expect(SortSelection.defaultFor(SortKey.priority).descending, isTrue);
      expect(SortSelection.defaultFor(SortKey.dueDate).descending, isFalse);
      expect(SortSelection.defaultFor(SortKey.title).descending, isFalse);
    });

    test('K3 고른 우선 순위·날짜·제목 칩을 다시 누르면 방향이 뒤집힌다', () {
      for (final key in [SortKey.priority, SortKey.dueDate, SortKey.title]) {
        final first = SortSelection.defaultFor(key);
        final flipped = selectSortChip(first, key);
        expect(flipped.descending, !first.descending, reason: key.name);
        expect(selectSortChip(flipped, key).descending, first.descending, reason: '${key.name} 한 번 더');
      }
    });

    test('K3 작성 날짜·수정된 날짜·태그·사용자 설정 칩은 다시 눌러도 바뀌지 않는다 (기본 방향 고정)', () {
      for (final key in [SortKey.createdAt, SortKey.modifiedAt, SortKey.tag, SortKey.customOrder]) {
        final first = SortSelection.defaultFor(key);
        expect(selectSortChip(first, key), first, reason: key.name);
      }
    });

    test('K3 다른 칩으로 옮기면 그 칩의 기본 방향으로 저장한다 (내림으로 뒤집힌 날짜 → 우선 순위는 내림, 제목은 오름)', () {
      const dateDesc = SortSelection(SortKey.dueDate, descending: true);
      expect(selectSortChip(dateDesc, SortKey.priority), const SortSelection(SortKey.priority, descending: true));
      expect(selectSortChip(dateDesc, SortKey.title), const SortSelection(SortKey.title, descending: false));
    });
  });

  group('§5.11.9 Q95 (6) 저장 문자열: 칩 ↔ 문자열 왕복, 모르는 문자열은 기본값 (R11)', () {
    const stored = {
      SortKey.customOrder: 'custom',
      SortKey.dueDate: 'dueDate',
      SortKey.createdAt: 'createdAt',
      SortKey.modifiedAt: 'modifiedAt',
      SortKey.title: 'title',
      SortKey.tag: 'tag',
      SortKey.priority: 'priority',
      SortKey.list: 'list',
      SortKey.none: 'none',
    };

    test('Q95 (6) 사용자 설정 custom·날짜 dueDate·작성 날짜 createdAt·수정된 날짜 modifiedAt·제목 title·태그 tag·우선 순위 priority·목록 list·없음 none', () {
      stored.forEach((key, text) => expect(storedValueOf(key), text, reason: key.name));
    });

    test('Q95 (6) 글자 → 기준 → 글자로 돌아온다', () {
      stored.forEach((key, text) {
        expect(sortKeyFromStored(text, fallback: SortKey.none), key, reason: text);
        expect(storedValueOf(sortKeyFromStored(text, fallback: SortKey.none)), text);
      });
    });

    test('Q95 (6) 모르는 글자·비어 있음은 기본값 (정렬 → 사용자 설정, 그룹 → 없음)', () {
      expect(sortKeyFromStored('banana', fallback: SortKey.customOrder), SortKey.customOrder);
      expect(sortKeyFromStored(null, fallback: SortKey.none), SortKey.none);
      expect(sortKeyFromStored('', fallback: SortKey.none), SortKey.none);
    });

    test('Q95 (6) 방향은 asc·desc, 모르는 글자는 그 칩의 기본 방향', () {
      expect(storedDirectionOf(descending: false), 'asc');
      expect(storedDirectionOf(descending: true), 'desc');
      expect(descendingFromStored('desc', fallback: false), isTrue);
      expect(descendingFromStored('asc', fallback: true), isFalse);
      expect(descendingFromStored('zzz', fallback: true), isTrue);
      expect(descendingFromStored(null, fallback: false), isFalse);
    });

    test('00 §2.2 새 목록 기본 저장값: sort_by = custom, group_by = none, sort_dir = asc', () {
      final d = newListDefaults();
      expect(storedValueOf(d.sort), 'custom');
      expect(storedValueOf(d.group), 'none');
      expect(storedDirectionOf(descending: false), 'asc');
    });
  });
}
