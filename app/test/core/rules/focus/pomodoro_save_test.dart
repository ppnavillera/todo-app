import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/focus/focus.dart';
import 'package:todo_app/core/rules/time/wall_clock.dart';

import '../../../support/shared_cases.dart';

DateTime? t(Object? v) => v == null ? null : parseWall(v as String);

void main() {
  runCasesOnce('s5_14_6_pomodoro_save.json', '§5.14.6 뽀모도로 기록 저장 판정 (shared-testdata)', (c) {
    final segments = [
      for (final s in (c.input['segments'] as List).cast<Map<String, dynamic>>())
        FocusSegment(
          kind: SegmentKind.values.byName(s['kind'] as String),
          start: t(s['start'])!,
          end: t(s['end']),
          targetId: s['targetId'] as int?,
          targetType: s['targetType'] as int?,
        ),
    ];
    final adjustSec = c.input['adjustSec'] as int?;
    final d = decidePomodoroSave(
      now: t(c.input['now'])!,
      lastSavedAt: t(c.input['lastSavedAt']),
      existingId: c.input['existingId'] as String?,
      segments: segments,
      start: t(c.input['start'])!,
      end: t(c.input['end'])!,
      endType: c.input['endType'] as int,
      adjust: adjustSec == null ? null : Duration(seconds: adjustSec),
    );
    final e = c.expect;
    if (e.containsKey('skipped')) {
      expect(d.skipped?.name, e['skipped']);
    }
    if (e['skipped'] != null) {
      expect(d.saves, isFalse);
      return;
    }
    expect(d.saves, isTrue);
    if (e.containsKey('valid')) expect(d.valid, e['valid']);
    if (e.containsKey('recordLengthSec')) expect(d.recordLength.inSeconds, e['recordLengthSec']);
    if (e.containsKey('pauseSec')) expect(d.pauseTotal.inSeconds, e['pauseSec']);
    if (e.containsKey('linked')) expect(d.linkedTaskId, e['linked']);
    if (e.containsKey('pomoState')) expect(d.pomoState, e['pomoState']);
    if (e.containsKey('state')) expect(d.state, e['state']);
    if (e.containsKey('returnsId')) expect(d.returnsId, e['returnsId']);
    if (e.containsKey('overwrite')) expect(d.overwriteExisting, e['overwrite']);
  });

  group('§5.14.6 저장 순서 세부', () {
    test('§5.14.6 5번 기록 길이가 5분 미만이면 무효 (일시정지를 많이 뺀 경우: 총 10분 − 일시정지 6분 = 4분)', () {
      final t0 = DateTime.utc(2026, 10, 21, 14);
      final segs = [
        FocusSegment(kind: SegmentKind.focus, start: t0, end: t0.add(const Duration(minutes: 2))),
        FocusSegment(kind: SegmentKind.pause, start: t0.add(const Duration(minutes: 2)), end: t0.add(const Duration(minutes: 8))),
        FocusSegment(kind: SegmentKind.focus, start: t0.add(const Duration(minutes: 8)), end: t0.add(const Duration(minutes: 10))),
        FocusSegment(kind: SegmentKind.focus, start: t0.add(const Duration(minutes: 10)), end: t0.add(const Duration(minutes: 13))),
      ];
      final d = decidePomodoroSave(
          now: t0, segments: segs, start: t0, end: t0.add(const Duration(minutes: 10)), endType: 1);
      expect(d.saves, isTrue); // 집중 합 7분 → 5분 관문 통과
      expect(d.recordLength, const Duration(minutes: 4));
      expect(d.valid, isFalse);
      expect(d.state, -1);
    });

    test('§5.14.6 11번 무효 기록도 만들어진다: 저장 판정이 skip 이 아니고 returnsId 만 false', () {
      final t0 = DateTime.utc(2026, 10, 21, 14);
      final d = decidePomodoroSave(
        now: t0,
        segments: [FocusSegment(kind: SegmentKind.focus, start: t0, end: t0.add(const Duration(minutes: 30)))],
        start: t0,
        end: t0.add(const Duration(minutes: 30)),
        endType: 2,
      );
      expect([d.saves, d.valid, d.returnsId], [true, false, false]);
    });
  });
}
