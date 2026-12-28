import 'dart:async';

import 'package:flutter/semantics.dart' show SemanticsBinding;
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';

/// 웹 엔진은 입력 요소가 포커스를 잃을 때 그 요소를 화면 뿌리로 넘기는 일을 한 박자 늦게(타이머로) 한다. 단추를 누른 직후 곧바로 칸에
/// 포커스를 돌려주면 그 늦은 일이 돌려받은 포커스를 다시 빼앗는다. 늦은 일은 단추를 누르기 전에 이미 예약돼 있으므로, 돌려주는 일을
/// 이 시간 뒤의 타이머로 미룬다 (타이머는 예약 시각 순으로 돈다). 디버그 빌드에서 재 본 값(타이머가 한 박자 늦게 도는 시간은 화면 일이 길수록 늘어나지만 순서는 바뀌지 않는다)이라 `[임시]` 다.
const Duration webInputRefocusDelay = Duration(milliseconds: 60);

/// 칸이 이어 칠 수 있게 포커스를 돌려준다. 접근성이 꺼져 있으면(입력 요소가 화면 위에 따로 있어 단추가 포커스를 가져가지 않는다) `requestFocus()` 한 번뿐이다.
/// 접근성이 켜져 있으면: 지금 Flutter 쪽 포커스를 놓았다가 [webInputRefocusDelay] 뒤에 다시 잡고 커서를 [cursor] 에 둔다.
/// 포커스를 놓았다 잡아야 입력 연결이 새로 열려 브라우저 포커스도 입력 요소로 돌아온다. 돌려주는 타이머는 칸이 사라질 때 취소한다.
///
/// 시험을 위한 주입 자리(4B-3 단계 1, 평가자 권장 (a)): [semanticsEnabled] 는 접근성이 켜졌는지 읽는 함수(기본값 = `SemanticsBinding.instance.semanticsEnabled`),
/// [schedule] 은 지연 실행(기본값 = `Timer.new`). 위젯 테스트에서는 접근성이 늘 켜진 것으로 읽혀 끈 갈래를 만들 수 없으므로 시험이 둘을 가짜로 바꾼다.
Timer? returnFocusToTextField({
  required FocusNode focusNode,
  required TextEditingController controller,
  required int cursor,
  bool Function()? semanticsEnabled,
  Timer Function(Duration delay, void Function() callback)? schedule,
}) {
  final enabled =
      semanticsEnabled ?? () => SemanticsBinding.instance.semanticsEnabled;
  if (!enabled()) {
    focusNode.requestFocus();
    return null;
  }
  focusNode.unfocus();
  return (schedule ?? Timer.new)(webInputRefocusDelay, () {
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

/// Enter 뒤에도 이어 치는 칸의 자판 동작 (spec §5.5, R1·Q254).
///
/// `done` 은 칸이 `onEditingComplete` 로 포커스를 지켜도 Flutter 가 입력 연결을 닫았다 다시 연다. 접근성을 켠 웹은 닫을 때 입력 요소의 포커스를
/// 빼고, 다시 열 때는 칸의 접근성 노드가 바뀌어야 요소에 붙는다. Flutter 포커스는 그대로라 붙지 않아 친 글이 앱에 닿지 않는다.
/// `unspecified` 는 연결을 다시 열지 않는다. 접근성이 꺼져 있으면 이 일이 없어 `done` 그대로 둔다.
TextInputAction keepTypingInputAction({bool Function()? semanticsEnabled}) {
  final enabled =
      semanticsEnabled ?? () => SemanticsBinding.instance.semanticsEnabled;
  return enabled() ? TextInputAction.unspecified : TextInputAction.done;
}
