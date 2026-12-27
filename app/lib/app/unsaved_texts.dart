import '../core/rules/quick_add/draft.dart';
import 'screen_strings.dart' as str;

/// 로그아웃 전에 저장하지 못하고 글이 남은 곳 (ITEM-116). [label] 은 알림 창에 보이는 이름이다.
enum TypedPlace {
  text(str.unsavedText),
  item(str.unsavedItem),
  add(str.unsavedAdd),
  quickAdd(str.unsavedQuickAdd),
  subtask(str.unsavedSubtask),
  tag(str.unsavedTag),
  window(str.unsavedWindow),
  otherPage(str.unsavedOtherPage),
  pending(str.unsavedPending);

  const TypedPlace(this.label);
  final String label;
}

/// 한 계정의 아직 저장하지 않은 글 (사람 결정 2026-12-26). 세션이 끊겨도 `AuthGate` 가 들고 있다가 같은 계정이 다시
/// 들어오면 새 묶음에 넘긴다. 다른 계정이 들어오거나 스스로 로그아웃하면 버린다.
/// 빠른 추가와 「항목 추가」의 글은 안드로이드에서 로컬 DB 에도 적어 앱이 꺼져도 남는다 (`draft_rows.dart`, E5·Q235).
/// 저장 단추가 있는 창의 글은 메모리에만 있어 앱을 다시 켜면 사라진다.
/// 여기 있는 글은 저절로 저장하지 않는다: 그 창을 다시 열면 칸에 보인다.
class UnsavedTexts {
  UnsavedTexts({
    QuickAddDrafts? quickAdd,
    Map<String, String>? windows,
    Map<String, String>? checklistAdd,
  }) : quickAdd = quickAdd ?? QuickAddDrafts(),
       windows = windows ?? {},
       checklistAdd = checklistAdd ?? {};

  /// 빠른 추가 두 칸.
  final QuickAddDrafts quickAdd;

  /// 저장 단추가 있는 창의 글 칸 (열쇠 → 글).
  final Map<String, String> windows;

  /// 더하지 못한 「항목 추가」 글 (할 일 ID → 글).
  final Map<String, String> checklistAdd;

  /// 「항목 추가」 글을 뺀 것: 웹의 치던 글 기록이 그 글을 갖고 있을 때 넘긴다. 나머지는 같은 것을 나눠 쓴다.
  UnsavedTexts withoutChecklistAdd() =>
      UnsavedTexts(quickAdd: quickAdd, windows: windows);
}

/// 저장 단추가 있는 창의 글 칸 하나. 창은 열 때 [take] 하고, **세션이 끝나 닫힐 때만**([ending]) [keep] 한다. 평소의 취소·Esc 는 버린다.
class DraftSlot {
  DraftSlot(this._texts, this._key, {required bool Function() ending})
    : _ending = ending;

  final Map<String, String> _texts;
  final String _key;
  final bool Function() _ending;

  bool get ending => _ending();

  /// 맡겨 둔 글을 꺼낸다. 없으면 null.
  String? take() => _texts.remove(_key);

  /// [text] 를 맡긴다. 비었거나 처음 값([initial]) 그대로면 맡기지 않는다.
  void keep(String text, {String initial = ''}) {
    if (text.trim().isNotEmpty && text != initial) {
      _texts[_key] = text;
    }
  }
}
