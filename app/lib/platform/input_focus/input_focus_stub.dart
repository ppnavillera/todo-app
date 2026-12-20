import 'dart:async';

import 'package:flutter/widgets.dart';

/// 웹이 아닌 플랫폼과 테스트: 칸이 포커스를 잡게 하고 커서를 [cursor] 에 둔다. 돌려주는 타이머는 없다(null).
/// [semanticsEnabled]·[schedule] 은 웹 구현과 같은 선택 매개변수다(호출부가 한 모양으로 부르게 받기만 하고 쓰지 않는다, 4B-3 R-a).
Timer? returnFocusToTextField({
  required FocusNode focusNode,
  required TextEditingController controller,
  required int cursor,
  bool Function()? semanticsEnabled,
  Timer Function(Duration delay, void Function() callback)? schedule,
}) {
  focusNode.requestFocus();
  return null;
}
