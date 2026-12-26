import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/rules/policies/policies.dart';

/// 접근성 이름이 붙은 글 칸 (상세의 제목·본문·항목·태그·이동 창 검색 등이 같이 쓴다, 4B-1 계약 A16).
///
/// `name_text_field.dart` 의 교훈을 그대로 따른다 (4A-2 검수 2회차 필수 수정 1): **글이 생기는 순간 접근성 구조(노드 번호·이름)가 바뀌면 안 된다.**
/// - 칸을 감싼 노드 [label](container) — 안드로이드 `content-desc` 용.
/// - 입력 칸(웹 INPUT) 자신 — 한 겹 더 `Semantics(label)` 로 감싼다. 이 노드는 입력 칸 노드에 합쳐진다.
/// - 눈에 보이는 안내 글 [hint] 는 `ExcludeSemantics` 로 접근성에서 뺀다 (안 빼면 빈 칸의 이름이 「이름 안내」로 겹친다).
/// 값에 따라 겹을 넣었다 빼지 않는다. 글이 들어오든 비든 같은 구조다.
class LabeledTextField extends StatelessWidget {
  const LabeledTextField({
    super.key,
    required this.label,
    required this.hint,
    required this.controller,
    this.focusNode,
    this.onChanged,
    this.onSubmitted,
    this.onEditingComplete,
    this.inputFormatters,
    this.style,
    this.hintStyle,
    this.maxLines,
    this.minLines,
    this.textInputAction,
    this.autofocus = false,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// 주면 Enter 의 기본 동작(포커스 빼기) 대신 부른다.
  final VoidCallback? onEditingComplete;
  final List<TextInputFormatter>? inputFormatters;
  final TextStyle? style;
  final TextStyle? hintStyle;

  /// null 이면 줄 수 제한 없이 늘어난다.
  final int? maxLines;
  final int? minLines;
  final TextInputAction? textInputAction;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      container: true,
      explicitChildNodes: true,
      child: Semantics(
        label: label,
        child: TextField(
          controller: controller,
          focusNode: focusNode,
          autofocus: autofocus,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          onEditingComplete: onEditingComplete,
          inputFormatters: inputFormatters,
          style: style,
          maxLines: maxLines,
          minLines: minLines,
          textInputAction: textInputAction,
          decoration: InputDecoration(
            isDense: true,
            border: InputBorder.none,
            contentPadding: EdgeInsets.zero,
            hint: ExcludeSemantics(
              child: Text(
                hint,
                style: (hintStyle ?? style ?? const TextStyle()).copyWith(
                  color: const Color(inputHintColor),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
