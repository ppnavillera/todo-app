import 'package:flutter/material.dart';

import '../../app/screen_strings.dart' as str;
import '../../core/rules/policies/policies.dart';

/// 이름 한 칸 입력 (새로 만들기 → 태그, 폴더 추가·이름 바꾸기, 태그 이름 바꾸기, 목록 추가·편집의 이름 칸이 같이 쓴다).
///
/// 접근성 이름 「이름」이 두 겹이다 (4A-1 평가자 권장 수정 3, 4A-2 계약 3장·A63):
/// - 칸을 감싼 노드 「이름」(container) — 안드로이드 `content-desc` 용, 수정 대화상자의 `제목 수정` 과 같은 방식.
/// - 입력 칸(웹 INPUT) 자신 — 입력 칸을 한 겹 더 `Semantics(label)` 로 감싼다. 이 노드는 `container` 가 아니라 입력 칸 노드에 합쳐진다.
///   칸이 비어 있든 글이 있든(목록 편집·폴더·태그 이름 바꾸기) 같은 이름이 늘 같은 구조로 붙는다 (A63).
///
/// 접근성 구조는 글자를 치는 동안 바뀌면 안 된다 (4A-2 검수 2회차 필수 수정 1): 값에 따라 이 겹을 넣었다 빼면
/// 첫 글자를 치는 순간 웹의 접근성 노드가 새로 만들어져 입력 칸이 교체되고 친 글이 사라진다.
/// 눈에 보이는 안내 글(「이름」)은 접근성에서 뺀다 — 안 빼면 빈 칸의 이름이 「이름 이름」으로 겹친다.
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

  /// 안내 글 모양 — `hintText` 의 기본 모양(머티리얼 3: 본문 큰 글씨)에 색만 원본 캡처에 맞춘다 (`inputHintColor`, 4B-1 A34).
  /// 글자 모양·크기는 그대로고 접근성 구조는 건드리지 않는다.
  TextStyle? _hintStyle(BuildContext context) {
    return Theme.of(
      context,
    ).textTheme.bodyLarge?.copyWith(color: const Color(inputHintColor));
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: str.a11yNameField,
      container: true,
      explicitChildNodes: true,
      // 안쪽 겹은 글이 있든 없든 늘 있다. 값에 따라 넣었다 뺐다 하면 첫 글자를 치는 순간 접근성 구조가 바뀌어
      // 웹에서 입력 칸이 새로 만들어지고 친 글이 사라진다 (4A-2 검수 2회차 필수 수정 1).
      child: Semantics(
        label: str.a11yNameField,
        child: TextField(
          controller: controller,
          autofocus: autofocus,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => onSubmitted(),
          decoration:
              (decoration ??
                      const InputDecoration(border: OutlineInputBorder()))
                  .copyWith(
                    hint: ExcludeSemantics(
                      child: Text(
                        str.nameFieldLabel,
                        style: _hintStyle(context),
                      ),
                    ),
                  ),
        ),
      ),
    );
  }
}
