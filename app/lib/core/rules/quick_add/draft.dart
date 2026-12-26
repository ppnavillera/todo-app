/// 빠른 추가 입력 보관 — spec.md §5.7 「아무것도 만들지 않고 닫으면 … 보관하고 저장하면 비운다」 [추정], F2 4 [확인], Q119 (4), 사람 결정 H-i, 4B-2 계약 단계 1·A20.
///
/// 앱이 켜져 있는 동안만 한 개(하위 할 일 전용 키는 따로 한 개) 보관한다 (`quickAddDraftScope` = `app-session`). 앱을 다시 불러오면 사라진다.
/// 세션이 끊겼다가 같은 계정이 다시 들어오면 되살린다. 다른 계정이 들어오거나 스스로 로그아웃하면 버린다 (사람 결정 2026-12-26).
/// 공백만 있는 글은 빈 칸으로 보고 보관하지 않는다 (Q61: 공백 제목은 저장이 막히므로 닫은 뒤 되살아나 뒤 입력에 붙지 않게 한다).
library;

import '../schedule/schedule_draft.dart';

/// 입력을 보관하는 열쇠: 일반 빠른 추가와 하위 할 일 전용 팝업은 섞이지 않는다 (§5.7 「결과는 요청 키로 …」).
enum QuickAddDraftKey { general, subtask }

class QuickAddDrafts {
  /// 보관 범위는 `quickAddDraftScope`(`policies.dart`, `app-session`) 하나뿐이라 따로 받지 않는다: 이 모듈은 앱이 켜져 있는 동안만 메모리에 둔다.
  QuickAddDrafts();

  final Map<QuickAddDraftKey, String> _drafts = {};
  final Map<QuickAddDraftKey, ScheduleDraft> _schedules = {};

  /// 아무것도 만들지 않고 닫을 때 부른다: [text] 가 비어 있지 않으면 고른 날짜·반복([schedule])과 함께 보관하고(사람 결정 2026-12-26),
  /// 비면(공백만 포함) 그 키의 보관을 지운다.
  void keep(QuickAddDraftKey key, String text, {ScheduleDraft? schedule}) {
    clear(key);
    if (text.trim().isNotEmpty) {
      _drafts[key] = text;
      if (schedule != null) {
        _schedules[key] = schedule;
      }
    }
  }

  /// 다시 열 때 되살릴 글. 없으면 빈 글자.
  String restore(QuickAddDraftKey key) => _drafts[key] ?? '';

  /// 글과 함께 보관한 날짜·반복. 고른 적이 없으면 null.
  ScheduleDraft? restoreSchedule(QuickAddDraftKey key) => _schedules[key];

  /// 저장하면 비운다.
  void clear(QuickAddDraftKey key) {
    _drafts.remove(key);
    _schedules.remove(key);
  }

  bool has(QuickAddDraftKey key) => _drafts.containsKey(key);
}
