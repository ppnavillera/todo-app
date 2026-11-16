/// 반복 규칙 저장 형식 — spec.md §5.9.1 [확인].
///
/// - 앞의 `RRULE:` 이 없으면 붙여서 읽는다. 날짜 직접 선택은 `ERULE:NAME=CUSTOM;BYDATE=yyyymmdd,…` (+`COUNT`·`UNTIL`·`TT_SKIP=HOLIDAY`).
/// - 일반 규칙은 표준 부분 뒤에 확장 키를 `TK_COMPLETEDCOUNT` → `TT_SKIP` → `TT_WORKDAY` 순으로 쓴다 (켜진 것만).
/// - 음력 등 다른 달력 표지는 범위 밖이라 읽을 때 보존만 한다 (표준 부분 키와 같은 자리에 그대로 남는다).
/// - `FREQ` 는 초·분·시·일·주·월·년 7가지를 모두 받는다.
library;

import '../policies/policies.dart';

/// `TT_SKIP` 값 3가지. 쓰는 순서도 이 순서다.
const List<String> skipKeys = ['HOLIDAY', 'WEEKEND', 'OFFICIAL_WORKDAY'];

/// 확장 키가 아닌 부분의 키 순서를 보존하는 반복 규칙.
class RepeatRule {
  RepeatRule({
    required this.isErule,
    required List<MapEntry<String, String?>> parts,
    this.completedCount,
    List<String> skip = const [],
    this.workday,
  })  : parts = List.unmodifiable(parts),
        skip = List.unmodifiable([
          for (final k in skipKeys)
            if (skip.contains(k)) k,
        ]);

  /// `ERULE:` 형식인가.
  final bool isErule;

  /// 확장 키를 뺀 부분 (키는 대문자, 값 없는 표지는 null). 읽은 순서 그대로.
  final List<MapEntry<String, String?>> parts;

  /// `TK_COMPLETEDCOUNT` (완료 회차 수).
  final int? completedCount;

  /// `TT_SKIP` 에 켜진 값 (HOLIDAY·WEEKEND·OFFICIAL_WORKDAY).
  final List<String> skip;

  /// `TT_WORKDAY` (1: 그달 첫 근무일, −1: 마지막 근무일 [추정]).
  final int? workday;

  static RepeatRule? tryParse(String? text) {
    final trimmed = text?.trim() ?? '';
    if (trimmed.isEmpty) {
      return null;
    }
    var body = trimmed;
    var isErule = false;
    final upper = body.toUpperCase();
    if (upper.startsWith('ERULE:')) {
      isErule = true;
      body = body.substring(6);
    } else if (upper.startsWith('RRULE:')) {
      body = body.substring(6);
    }
    final parts = <MapEntry<String, String?>>[];
    int? completed;
    var skip = <String>[];
    int? workday;
    for (final token in body.split(';')) {
      if (token.trim().isEmpty) {
        continue;
      }
      final eq = token.indexOf('=');
      final key = (eq < 0 ? token : token.substring(0, eq)).trim().toUpperCase();
      final value = eq < 0 ? null : token.substring(eq + 1).trim();
      switch (key) {
        case 'TK_COMPLETEDCOUNT':
          completed = int.tryParse(value ?? '');
        case 'TT_SKIP':
          skip = [for (final v in (value ?? '').split(',')) v.trim().toUpperCase()];
        case 'TT_WORKDAY':
          workday = int.tryParse(value ?? '');
        default:
          parts.add(MapEntry(key, value));
      }
    }
    return RepeatRule(isErule: isErule, parts: parts, completedCount: completed, skip: skip, workday: workday);
  }

  /// 규칙 문자열. [prefix] 가 false 면 `RRULE:`/`ERULE:` 접두어를 뺀다.
  String format({bool prefix = true}) {
    final ordered = [...parts];
    if (!isErule && freqKeyFirst) {
      final i = ordered.indexWhere((e) => e.key == 'FREQ');
      if (i > 0) {
        ordered.insert(0, ordered.removeAt(i));
      }
    }
    final tokens = <String>[
      for (final e in ordered) e.value == null ? e.key : '${e.key}=${e.value}',
    ];
    // §5.9.1 [확인] 확장 키 순서: TK_COMPLETEDCOUNT → TT_SKIP → TT_WORKDAY.
    if (completedCount != null) tokens.add('TK_COMPLETEDCOUNT=$completedCount');
    if (skip.isNotEmpty) tokens.add('TT_SKIP=${skip.join(',')}');
    if (workday != null) tokens.add('TT_WORKDAY=$workday');
    final body = tokens.join(';');
    return prefix ? '${isErule ? 'ERULE' : 'RRULE'}:$body' : body;
  }

  String? part(String key) {
    for (final e in parts) {
      if (e.key == key) {
        return e.value;
      }
    }
    return null;
  }

  bool hasPart(String key) => parts.any((e) => e.key == key);

  String? get freq => part('FREQ')?.toUpperCase();

  /// `FREQ=NONE` 은 발생일 없음.
  bool get isNone => freq == 'NONE';

  int get interval {
    final v = int.tryParse(part('INTERVAL') ?? '');
    return v == null || v < 1 ? 1 : v;
  }

  int? get count => int.tryParse(part('COUNT') ?? '');

  String? get until => part('UNTIL');

  List<String> get byDay => _list('BYDAY');

  List<int> get byMonthDay => [for (final v in _list('BYMONTHDAY')) ?int.tryParse(v)];

  List<int> get byMonth => [for (final v in _list('BYMONTH')) ?int.tryParse(v)];

  /// `ERULE:NAME=CUSTOM;BYDATE=…` (날짜 목록 모드).
  bool get isDatesMode => isErule && part('NAME')?.toUpperCase() == 'CUSTOM';

  /// `BYDATE` 의 `yyyymmdd` 문자열들.
  List<String> get byDate => _list('BYDATE');

  List<String> _list(String key) {
    final v = part(key);
    if (v == null || v.isEmpty) {
      return const [];
    }
    return [for (final s in v.split(',')) if (s.trim().isNotEmpty) s.trim()];
  }

  RepeatRule copyWith({
    List<MapEntry<String, String?>>? parts,
    Object? completedCount = _keep,
    List<String>? skip,
    Object? workday = _keep,
  }) =>
      RepeatRule(
        isErule: isErule,
        parts: parts ?? this.parts,
        completedCount: identical(completedCount, _keep) ? this.completedCount : completedCount as int?,
        skip: skip ?? this.skip,
        workday: identical(workday, _keep) ? this.workday : workday as int?,
      );

  /// 키 [key] 의 값을 바꾼다 (없으면 끝에 더한다). [value] 가 null 이면 그 키를 지운다.
  RepeatRule withPart(String key, String? value) {
    final next = <MapEntry<String, String?>>[];
    var found = false;
    for (final e in parts) {
      if (e.key == key) {
        found = true;
        if (value != null) {
          next.add(MapEntry(key, value));
        }
      } else {
        next.add(e);
      }
    }
    if (!found && value != null) {
      next.add(MapEntry(key, value));
    }
    return copyWith(parts: next);
  }

  RepeatRule withoutPart(String key) => withPart(key, null);

  @override
  bool operator ==(Object other) => other is RepeatRule && other.format() == format();

  @override
  int get hashCode => format().hashCode;

  @override
  String toString() => format();
}

const Object _keep = Object();
