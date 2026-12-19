import 'dart:async';

import 'package:flutter/widgets.dart';

/// 웹 엔진은 입력 요소가 포커스를 잃을 때 그 요소를 화면 뿌리로 넘기는 일을 한 박자 늦게(타이머로) 한다. 단추를 누른 직후 곧바로 칸에
/// 포커스를 돌려주면 그 늦은 일이 돌려받은 포커스를 다시 빼앗는다. 늦은 일은 단추를 누르기 전에 이미 예약돼 있으므로, 돌려주는 일을
/// 이 시간 뒤의 타이머로 미룬다 (타이머는 예약 시각 순으로 돈다). 디버그 빌드에서 재 본 값이라 `[임시]` 다 (Q127 (4) 에 적음).
const Duration webInputRefocusDelay = Duration(milliseconds: 60);

/// 칸이 이어 칠 수 있게 포커스를 돌려준다: 지금 Flutter 쪽 포커스를 놓았다가 [webInputRefocusDelay] 뒤에 다시 잡고 커서를 [cursor] 에 둔다.
/// 포커스를 놓았다 잡아야 입력 연결이 새로 열려 브라우저 포커스도 입력 요소로 돌아온다. 돌려주는 타이머는 칸이 사라질 때 취소한다.
Timer? returnFocusToTextField({
  required FocusNode focusNode,
  required TextEditingController controller,
  required int cursor,
}) {
  focusNode.unfocus();
  return Timer(webInputRefocusDelay, () {
    focusNode.requestFocus();
    // 웹의 한 줄 칸은 포커스를 받으면 글 전체를 고르므로(`selectAllOnFocus`), 그 처리가 끝난 뒤에 커서를 되돌린다
    // (안 그러면 이어 치는 글이 앞의 글을 덮어쓴다).
    scheduleMicrotask(() {
      final length = controller.text.length;
      controller.selection = TextSelection.collapsed(
        offset: cursor < 0 ? length : (cursor > length ? length : cursor),
      );
    });
  });
}
