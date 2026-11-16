import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/core/rules/time/wall_clock.dart';
import 'package:todo_app/core/rules/time_grid/time_grid.dart';

import '../../../support/shared_cases.dart';
import '../../../support/zones.dart';

DateTime? wall(Object? v) => v == null ? null : parseWall(v as String);

void main() {
  initZones();

  runCases('s5_13_5_time_grid.json', '§5.13.5 세로 위치·높이·새 일정 미리보기 (shared-testdata)', (c, zone) {
    final day = parseWall(c.input['day'] as String);
    if (c.input['op'] == 'vertical') {
      final v = chipVertical(
        ChipSource(id: 'c', start: wall(c.input['start'])!, end: wall(c.input['end'])),
        day: day,
        hourHeight: (c.input['hourHeight'] as num).toDouble(),
        minHeight: (c.input['minHeight'] as num).toDouble(),
      );
      expect(v.top, (c.expect['top'] as num).toDouble());
      expect(v.bottomRaw, (c.expect['bottomRaw'] as num).toDouble());
      expect(v.bottom, (c.expect['bottom'] as num).toDouble());
    } else {
      final r = previewRect(
        start: wall(c.input['start'])!,
        end: wall(c.input['end']),
        columnDay: day,
        hourHeight: (c.input['hourHeight'] as num).toDouble(),
        minHeight: (c.input['minHeight'] as num).toDouble(),
      );
      final exp = c.expect['rect'] as Map?;
      if (exp == null) {
        expect(r, isNull);
      } else {
        expect(r!.top, (exp['top'] as num).toDouble());
        expect(r.height, (exp['height'] as num).toDouble());
      }
    }
  });

  group('§5.13.5 아래 끝 보정 횟수 (Q44, 정책 chipBottomTrimAppliedOnce)', () {
    test('§5.13.5 Q44 보정은 한 번만 적용한다 (기본): 배치 단계에서 따로 또 줄이지 않는다', () {
      final v = chipVertical(
        ChipSource(id: 'c', start: parseWall('2026-10-21T09:00'), end: parseWall('2026-10-21T10:30')),
        day: parseWall('2026-10-21'),
        hourHeight: 60,
        minHeight: 12,
      );
      expect(v.bottom, 628);
      final placed = layoutChips([PlacedChip(id: 'c', top: v.top, bottom: v.bottom)], totalWidth: 300);
      expect(placed.single.bottom, 628);
      expect(chipBottomTrimAppliedOnce, isTrue);
    });

    test('§5.13.5 Q44 반대 갈래(두 번 적용): 배치 단계에서 한 번 더 2dp 줄어 값이 다르다 (626)', () {
      final placed = layoutChips([const PlacedChip(id: 'c', top: 540, bottom: 628)], totalWidth: 300, trimAppliedOnce: false);
      expect(placed.single.bottom, 626);
    });

    test('§5.13.5 보정 전 값은 trim=false 로 얻는다', () {
      final v = chipVertical(
        ChipSource(id: 'c', start: parseWall('2026-10-21T09:00'), end: parseWall('2026-10-21T10:30')),
        day: parseWall('2026-10-21'),
        hourHeight: 60,
        minHeight: 12,
        trim: false,
      );
      expect(v.bottom, 630);
    });
  });
}
