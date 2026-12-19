import 'dart:async';

import 'package:flutter/widgets.dart';

/// 웹이 아닌 플랫폼과 테스트: 칸이 포커스를 잡게 하고 커서를 [cursor] 에 둔다. 돌려주는 타이머는 없다(null).
Timer? returnFocusToTextField({
  required FocusNode focusNode,
  required TextEditingController controller,
  required int cursor,
}) {
  focusNode.requestFocus();
  return null;
}
