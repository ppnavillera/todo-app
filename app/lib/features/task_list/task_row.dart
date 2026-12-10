import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../app/screen_strings.dart' as str;
import '../../core/rules/list_rules/list_rules.dart';
import '../../core/rules/policies/policies.dart';

/// `lists.color` 의 hex 글자(`#FF6161`)를 색으로. 읽지 못하면 null (색 띠를 그리지 않는다).
Color? parseListColor(String? hex) {
  if (hex == null || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(hex)) {
    return null;
  }
  return Color(0xFF000000 | int.parse(hex.substring(1), radix: 16));
}

/// 우선순위 값 → 체크 상자 색 (spec §4.5, `policies.dart` 의 [priorityColors] [추정]).
Color priorityColorOf(int priority) =>
    Color(priorityColors[priorityStep(priority)]!);

/// 행 한 줄의 들여쓰기 한 단계 폭.
const double rowIndentStep = 24;

/// 행 하나의 모양 (`03-inbox`·`04-today`·`05-next7`): 체크 상자(우선순위 색)·제목·오른쪽 날짜 글자·본문 아이콘·접기 표시.
/// 체크 상자는 4단계(ITEM-185)까지 눌리지 않는 그림이다. 행의 임시 수정·삭제 단추(원본에는 없음, 3B·1T 검사가 쓴다)는 호출하는 쪽이 [trailing] 으로 넣는다.
class TaskRowTile extends StatelessWidget {
  const TaskRowTile({
    super.key,
    required this.row,
    required this.showListStrip,
    required this.trailing,
    required this.onToggleFold,
  });

  final ViewRow row;

  /// 소속 목록 색 띠를 그리는가 (특수·태그·폴더 보기).
  final bool showListStrip;

  /// 오른쪽 끝에 더하는 임시 단추들.
  final Widget trailing;

  /// 접기 표시를 눌렀다 (하위 할 일이 있는 행만).
  final VoidCallback onToggleFold;

  @override
  Widget build(BuildContext context) {
    final task = row.task;
    final item = row.checklist;
    final title = task?.title ?? item?.title ?? '';
    final strip = showListStrip ? parseListColor(row.listColor) : null;
    final boxColor = task == null
        ? const Color(0xFFABADAD)
        : priorityColorOf(task.priority);
    final textTheme = Theme.of(context).textTheme;
    return Stack(
      children: [
        if (strip != null)
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 3,
            child: ColoredBox(color: strip),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(16 + row.depth * rowIndentStep, 0, 4, 0),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Row(
              children: [
                // 체크 상자는 눌리지 않는 그림이다 (4단계). 노트는 체크 상자가 없다. 체크리스트 항목은 접근성 이름만 비활성으로 둔다 (4B 까지, R9).
                if (item != null)
                  Semantics(
                    label: str.a11yTaskComplete(title),
                    checked: false,
                    enabled: false,
                    excludeSemantics: true,
                    child: _CheckBox(color: boxColor),
                  )
                else if (task!.isNote)
                  const ExcludeSemantics(
                    child: Icon(
                      Icons.sticky_note_2_outlined,
                      size: 20,
                      color: Color(0xFF9A9CA6),
                    ),
                  )
                else
                  ExcludeSemantics(child: _CheckBox(color: boxColor)),
                const SizedBox(width: 12),
                // 행 본문의 접근성 이름 = 제목 그대로 (제목만 든 노드).
                Expanded(
                  child: Semantics(
                    container: true,
                    label: title,
                    excludeSemantics: true,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        title,
                        style: textTheme.bodyLarge?.copyWith(
                          fontSize: 16,
                          color: const Color(0xFF222222),
                        ),
                      ),
                    ),
                  ),
                ),
                if (row.dateLabel != null ||
                    (task?.hasContent ?? false) ||
                    row.childCount > 0)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: _RightColumn(row: row),
                  ),
                if (row.childCount > 0)
                  Semantics(
                    container: true,
                    label: row.collapsed
                        ? str.a11yTaskExpand(title)
                        : str.a11yTaskCollapse(title),
                    button: true,
                    onTap: onToggleFold,
                    excludeSemantics: true,
                    child: SizedBox(
                      width: 32,
                      height: 44,
                      child: InkWell(
                        onTap: onToggleFold,
                        child: Icon(
                          row.collapsed
                              ? Icons.chevron_right
                              : Icons.expand_more,
                          size: 20,
                          color: const Color(0xFF8B8D96),
                        ),
                      ),
                    ),
                  ),
                trailing,
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// 날짜 글자(파랑)와 그 아래 본문 아이콘·하위 할 일 개수.
class _RightColumn extends StatelessWidget {
  const _RightColumn({required this.row});

  final ViewRow row;

  @override
  Widget build(BuildContext context) {
    final task = row.task;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (row.dateLabel != null)
          Semantics(
            container: true,
            label: row.dateLabel,
            excludeSemantics: true,
            child: Text(
              row.dateLabel!,
              style: const TextStyle(fontSize: 12, color: appPrimaryColor),
            ),
          ),
        if ((task?.hasContent ?? false) || row.childCount > 0)
          ExcludeSemantics(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (row.childCount > 0) ...[
                  const Icon(
                    Icons.subdirectory_arrow_right,
                    size: 14,
                    color: Color(0xFF9A9CA6),
                  ),
                  Text(
                    '${row.childCount}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF9A9CA6),
                    ),
                  ),
                ],
                if (task?.hasContent ?? false)
                  const Padding(
                    padding: EdgeInsets.only(left: 2),
                    child: Icon(
                      Icons.article_outlined,
                      size: 14,
                      color: Color(0xFF9A9CA6),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _CheckBox extends StatelessWidget {
  const _CheckBox({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: color, width: 1.6),
      ),
    );
  }
}

/// 묶음 머리글 한 줄 (`05-next7`): 「{요일}, 오늘」 글자·개수·∨.
class SectionHeaderTile extends StatelessWidget {
  const SectionHeaderTile({
    super.key,
    required this.text,
    required this.count,
    required this.collapsed,
    required this.onToggle,
  });

  final String text;
  final int count;
  final bool collapsed;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 4, 0),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                container: true,
                header: true,
                label: text,
                excludeSemantics: true,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    text,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF222222),
                    ),
                  ),
                ),
              ),
            ),
            Semantics(
              container: true,
              label: '$count',
              excludeSemantics: true,
              child: Text(
                '$count',
                style: const TextStyle(fontSize: 15, color: Color(0xFF9A9CA6)),
              ),
            ),
            Semantics(
              container: true,
              label: collapsed
                  ? str.a11yHeaderExpand(text)
                  : str.a11yHeaderCollapse(text),
              button: true,
              onTap: onToggle,
              excludeSemantics: true,
              child: SizedBox(
                width: 36,
                height: 48,
                child: InkWell(
                  onTap: onToggle,
                  child: Icon(
                    collapsed ? Icons.expand_less : Icons.expand_more,
                    size: 20,
                    color: const Color(0xFF8B8D96),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
