/// 저장하지 못한 글을 칸의 글 앞에 돌려놓는다 (spec §5.7·§5.5, Q230, 사람 결정 2026-12-26). 빠른 추가 칸과 「항목 추가」 칸이 같이 쓴다.
///
/// 둘 다 남긴다: 「보낸 글 + 공백 + 그 뒤에 친 글」. 여럿이 차례로 실패하면 보낸 순서대로 앞에 쌓인다.
class ReturnedText {
  /// 지금까지 칸 앞에 돌려놓은 글.
  String? _head;

  /// 칸의 글을 떼어 보냈다. 앞서 돌려놓은 글은 거기 들어 있으므로 순서 기록을 새로 시작한다.
  void reset() => _head = null;

  /// [older] 는 지금까지의 무엇보다 먼저 친 글(지난 실행에서 적어 둔 것)이다: 맨 앞에 둔다. 그 뒤에 실패한 것은 이 뒤에 온다.
  String prepend(String older, String current) {
    final before = _head;
    _head =
        before != null &&
            (current == before || current.startsWith('$before '))
        ? '$older $before'
        : older;
    return current.trim().isEmpty ? older : '$older $current';
  }

  /// 저장하지 못한 [failed] 를 칸의 글 [current] 와 합친 모양.
  String merge(String failed, String current) {
    var head = failed;
    var rest = current;
    final before = _head;
    if (before != null &&
        (current == before || current.startsWith('$before '))) {
      head = '$before $failed';
      rest = current == before ? '' : current.substring(before.length + 1);
    }
    _head = head;
    return rest.trim().isEmpty ? head : '$head $rest';
  }
}
