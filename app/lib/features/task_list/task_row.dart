import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../app/app_theme.dart';
import '../../app/screen_strings.dart' as str;
import '../../core/rules/list_rules/list_rules.dart';
import '../../core/rules/policies/policies.dart';
import '../common/row_focus.dart';
import '../quick_date/line_icons.dart';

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

/// 완료를 막은 체크 상자의 흐림 (5A 계약 3.2).
const double blockedCheckOpacity = 0.4;

/// 완료·포기한 줄의 글자·날짜 색. 취소선은 없다 (`6-03`·`62`·`6-21a`, 6A A93).
const Color doneRowColor = Color(0xFF9A9CA6);

/// 행 한 줄의 들여쓰기 한 단계 폭.
const double rowIndentStep = 24;

/// 행 하나의 모양 (`03-inbox`·`04-today`·`05-next7`): 체크 상자(우선순위 색)·제목·오른쪽 날짜 글자·본문 아이콘·접기 표시.
/// 체크 상자(ITEM-185)를 누르면 [onComplete] 를 부른다. 열린 반복 할 일(6단계 전)의 상자는 흐리고 누르면 [onBlockedComplete] 를 부른다.
/// 체크리스트 항목 행(4B)의 체크 상자는 눌리지 않는다. 밀기는 바깥의 `SwipeRow` 가 맡고, 마우스 올림 단추만 [hover] 로 받는다.
class TaskRowTile extends StatelessWidget {
  const TaskRowTile({
    super.key,
    required this.row,
    required this.showListStrip,
    required this.onToggleFold,
    this.onComplete,
    this.onBlockedComplete,
    this.onOpen,
    this.hover,
    this.semanticsActions,
  });

  final ViewRow row;

  /// 소속 목록 색 띠를 그리는가 (특수·태그·폴더 보기).
  final bool showListStrip;

  /// 접기 표시를 눌렀다 (하위 할 일이 있는 행만).
  final VoidCallback onToggleFold;

  /// 체크 상자를 눌렀다 (열린 할 일 행만). null 이면 눌러도 아무 일이 없다.
  final VoidCallback? onComplete;

  /// 열린 반복 할 일의 체크 상자를 눌렀다 (완료하지 않고 안내만).
  final VoidCallback? onBlockedComplete;

  /// 제목 영역을 눌러 상세를 연다 (접근성 이름 `{제목} 열기`). 할 일 행에만 있고 체크리스트 항목 행은 눌러도 열지 않는다 (4B-1 Q113). null 이면 열지 않는다.
  final VoidCallback? onOpen;

  /// 제목·날짜 글자 위에 겹치는 마우스 올림 단추들. 오른쪽 끝의 접기 표시는 가리거나 밀지 않는다.
  final Widget? hover;

  /// 화면 읽기의 동작 「완료」·「삭제」·「이동」 (밀기 단추와 같은 일). `{제목} 열기` 노드에 단다.
  final Map<CustomSemanticsAction, VoidCallback>? semanticsActions;

  Widget _titleNode(TextTheme textTheme, String title, bool done) {
    final blank = title.isEmpty;
    final shown = blank ? str.emptyTitleText : title;
    return Semantics(
      container: true,
      label: shown,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Text(
          shown,
          style: textTheme.bodyLarge?.copyWith(
            fontSize: 16,
            color: done || blank ? doneRowColor : const Color(0xFF222222),
          ),
        ),
      ),
    );
  }

  /// 제목 영역 전체가 `{제목} 열기` 버튼이다 (할 일 행만, [onOpen] 이 있을 때).
  Widget _openable(Widget titleNode) {
    final open = onOpen;
    final task = row.task;
    if (open == null || task == null) {
      return titleNode;
    }
    return Semantics(
      container: true,
      explicitChildNodes: true,
      button: true,
      label: str.a11yTaskOpen(task.title),
      onTap: open,
      customSemanticsActions: semanticsActions,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: open,
        child: titleNode,
      ),
    );
  }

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
    // 방금 완료한 줄(150ms 동안 목록에 남는다)은 바로 완료 모양이다 (§5.11.6).
    final done = task != null && (task.status != 0 || task.completing);
    final blocked = task != null && task.hasRepeat && !done;
    final body = Stack(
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
                // 노트는 체크 상자가 없다. 체크리스트 항목은 접근성 이름만 비활성으로 둔다 (4B 까지, R9). 반복 할 일도 6단계까지 비활성이다.
                if (item != null)
                  TaskCheckBox(
                    title: title,
                    color: boxColor,
                    checked: false,
                    enabled: false,
                  )
                else if (task!.isNote)
                  const Padding(
                    padding: EdgeInsets.only(right: 12),
                    child: ExcludeSemantics(
                      child: Icon(
                        Icons.sticky_note_2_outlined,
                        size: 20,
                        color: Color(0xFF9A9CA6),
                      ),
                    ),
                  )
                else
                  TaskCheckBox(
                    title: title,
                    color: boxColor,
                    checked: done,
                    faded: blocked,
                    lined: task.isChecklist,
                    enabled:
                        !task.completing &&
                        (blocked ? onBlockedComplete : onComplete) != null,
                    onTap: blocked ? onBlockedComplete : onComplete,
                  ),
                // 행 본문의 접근성 이름 = 제목 그대로 (제목만 든 노드). 제목이 비면 회색 「제목 없음」 [임시, Q84·Q109].
                // 상세를 여는 행이면 그 노드를 `{제목} 열기` 버튼이 감싸지만 제목 노드는 따로 남는다 (합치지 않는다).
                Expanded(
                  child: Stack(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _openable(
                              _titleNode(textTheme, title, done),
                            ),
                          ),
                          if (row.dateLabel != null ||
                              (task?.repeatMark ?? false) ||
                              (task?.hasReminder ?? false) ||
                              (task?.hasContent ?? false) ||
                              row.childCount > 0)
                            Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: _RightColumn(row: row, done: done),
                            ),
                          if (task != null && showsProgressRing(task))
                            ChecklistProgressRing(task: task),
                        ],
                      ),
                      if (hover != null)
                        Positioned(
                          top: 0,
                          bottom: 0,
                          right: 0,
                          child: Center(child: hover),
                        ),
                    ],
                  ),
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
              ],
            ),
          ),
        ),
      ],
    );
    return RowFocus(onActivate: task == null ? null : onOpen, child: body);
  }
}

/// 줄에 진행률 원을 그리는 체크리스트 할 일인가 (A95).
bool showsProgressRing(MenuTaskRow task) =>
    task.isChecklist &&
    (!checklistRowHidesZeroProgressRing || task.progress > 0);

/// 줄 오른쪽의 진행률 원 (`13`·`15`).
class ChecklistProgressRing extends StatelessWidget {
  ChecklistProgressRing({required this.task})
    : super(key: Key('row-progress-${task.id}'));

  final MenuTaskRow task;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Padding(
      padding: const EdgeInsets.only(left: 8),
      child: SizedBox(
        width: 14,
        height: 14,
        child: CircularProgressIndicator(
          value: task.progress / 100,
          strokeWidth: 2.5,
          color: doneRowColor,
          backgroundColor: const Color(0xFFE6E7EB),
        ),
      ),
    ),
  );
}

/// 날짜 글자와 그 아래 반복 그림·본문 아이콘·하위 할 일 그림(개수 숫자 없음, A94).
class _RightColumn extends StatelessWidget {
  const _RightColumn({required this.row, required this.done});

  final ViewRow row;
  final bool done;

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
              style: TextStyle(
                fontSize: 12,
                // 지난 날짜는 빨강, 오늘·앞으로의 날짜는 앱 파랑 [확인: 원본 화면].
                color: done
                    ? doneRowColor
                    : row.dateIsPast
                    ? const Color(rowDateOverdueColor)
                    : appPrimaryColor,
              ),
            ),
          ),
        if ((task?.repeatMark ?? false) ||
            (task?.hasReminder ?? false) ||
            (task?.hasContent ?? false) ||
            row.childCount > 0)
          ExcludeSemantics(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (task?.repeatMark ?? false)
                  Padding(
                    key: Key('row-repeat-${task!.id}'),
                    padding: const EdgeInsets.only(right: 2),
                    child: const LineIcon(
                      LineGlyph.repeat,
                      size: 14,
                      color: Color(0xFF9A9CA6),
                    ),
                  ),
                if (task?.hasReminder ?? false)
                  Padding(
                    key: Key('row-alarm-${task!.id}'),
                    padding: const EdgeInsets.only(right: 2),
                    child: const LineIcon(
                      LineGlyph.alarm,
                      size: 14,
                      color: Color(0xFF9A9CA6),
                    ),
                  ),
                if (row.childCount > 0)
                  const Icon(
                    Icons.subdirectory_arrow_right,
                    size: 14,
                    color: Color(0xFF9A9CA6),
                  ),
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

/// 체크 상자: 우선순위 색 테두리 네모, 완료면 색으로 채우고 체크 표시. 눌리는 면은 가로 30(상자 + 제목과의 간격)·세로 44 이다.
/// 접근성 이름은 `{제목} 완료`, 완료 칸의 줄은 [completedRow] 로 `{제목} 완료 해제`. 노드는 이 상자 하나뿐이다 (행 노드와 합쳐지지 않게 `container`).
class TaskCheckBox extends StatelessWidget {
  const TaskCheckBox({
    super.key,
    required this.title,
    required this.color,
    required this.checked,
    this.enabled = true,
    this.onTap,
    this.completedRow = false,
    this.label,
    this.faded = false,
    this.lined = false,
  });

  final String title;
  final Color color;
  final bool checked;
  final bool enabled;
  final VoidCallback? onTap;

  /// 접근성 이름을 이 글자로 쓴다 (상세의 체크 상자처럼 목록 행의 `{제목} 완료` 와 겹치면 안 될 때). 없으면 `{제목} 완료`·`{제목} 완료 해제`.
  final String? label;

  /// 체크리스트 할 일의 줄 그어진 상자 (A95). 체크되면 다른 상자와 같이 채운다.
  final bool lined;

  /// 흐리게 그린다 (눌리지만 완료하지 않는 상자).
  final bool faded;

  /// 완료 칸의 줄인가 (이름이 「완료 해제」).
  final bool completedRow;

  Widget _faded(Widget box) =>
      faded ? Opacity(opacity: blockedCheckOpacity, child: box) : box;

  @override
  Widget build(BuildContext context) {
    final tap = enabled ? onTap : null;
    return Semantics(
      container: true,
      label:
          label ??
          (completedRow
              ? str.a11yTaskUncomplete(title)
              : str.a11yTaskComplete(title)),
      checked: checked,
      enabled: enabled,
      onTap: tap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: tap,
        child: SizedBox(
          width: 30,
          height: 44,
          child: Align(
            alignment: Alignment.centerLeft,
            child: _faded(
              Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: checked ? color : null,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: color, width: 1.6),
                ),
                child: checked
                    ? const Icon(Icons.check, size: 13, color: Colors.white)
                    : lined
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          for (var i = 0; i < 3; i++)
                            Container(width: 9, height: 1.4, color: color),
                        ],
                      )
                    : null,
              ),
            ),
          ),
        ),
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
