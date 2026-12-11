import 'package:flutter/material.dart';

import '../../app/screen_strings.dart' as str;

/// 이름 한 칸 입력 (새로 만들기 → 태그, 폴더 추가·이름 바꾸기, 태그 이름 바꾸기, 목록 추가·편집의 이름 칸이 같이 쓴다).
///
/// 접근성 이름 「이름」이 두 겹이다 (4A-1 평가자 권장 수정 3, 4A-2 계약 3장·A63):
/// - 칸을 감싼 노드 「이름」(container) — 안드로이드 `content-desc` 용, 수정 대화상자의 `제목 수정` 과 같은 방식.
/// - 입력 칸(웹 INPUT) 자신 — 칸이 비어 있으면 눈에 보이는 안내 글(`hintText`)이 INPUT 의 이름이다 (로그인 칸 방식, `getByRole('textbox', {name:'이름'})`).
///   칸에 글이 미리 들어가면(목록 편집·폴더·태그 이름 바꾸기) 안내 글이 사라져 INPUT 이 이름을 잃는다(4A-2 검수 1회차 필수 수정 1).
///   그래서 글이 있을 때는 입력 칸을 한 겹 더 `Semantics(label)` 로 감싼다. 이 노드는 `container` 가 아니라 입력 칸 노드에 합쳐진다.
///   비어 있을 때는 안내 글과 겹쳐 「이름 이름」이 되지 않도록 뺀다.
class NameTextField extends StatelessWidget {
  const NameTextField({
    super.key,
    required this.controller,
    required this.onSubmitted,
    this.autofocus = true,
    this.decoration,
  });

  final TextEditingController controller;
  final VoidCallback onSubmitted;
  final bool autofocus;

  /// 목록 추가·편집 화면처럼 모양이 다른 곳이 덮어쓴다. `hintText` 는 늘 「이름」이어야 해서 이 위젯이 채운다.
  final InputDecoration? decoration;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: str.a11yNameField,
      container: true,
      explicitChildNodes: true,
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller,
        builder: (context, value, field) => Semantics(
          label: value.text.isEmpty ? null : str.a11yNameField,
          child: field,
        ),
        child: TextField(
          controller: controller,
          autofocus: autofocus,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => onSubmitted(),
          decoration:
              (decoration ??
                      const InputDecoration(border: OutlineInputBorder()))
                  .copyWith(hintText: str.nameFieldLabel),
        ),
      ),
    );
  }
}
