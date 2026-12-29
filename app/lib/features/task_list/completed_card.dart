import 'package:flutter/material.dart';

import '../../app/screen_strings.dart' as str;
import '../../core/rules/list_rules/list_rules.dart';
import '../../core/rules/policies/policies.dart';
import 'task_row.dart';

/// 목록 아래 완료 칸 (ITEM-217, spec §5.11.10 [확인], 4A-2 계약 단계 4): 「완료됨」 머리글·개수·∨ 아래에 완료한 할 일이 닫은 시각이 늦은 것부터
/// 나온다. 처음에는 [completedLoadMoreCount] 개까지만 보이고, 더 있으면(한도 + 1 판정) 맨 아래에 「더 불러오기」가 있어 누를 때마다 그만큼 더 보인다.
/// 줄의 체크 상자는 접근성 이름 `{제목} 완료 해제` 이고 누르면 미완료로 돌린다 ([onReopen]). 접힘은 이 화면의 상태일 뿐 저장하지 않는다.
class CompletedCard extends StatefulWidget {
  const CompletedCard({
    super.key,
    required this.tasks,
    required this.onReopen,
    this.onEnterSelection,
    this.dateLabelOf,
  });

  /// 줄 오른쪽의 날짜·시각 글자 (없으면 null). 옅게 보인다 (A93).
  final String? Function(MenuTaskRow task)? dateLabelOf;

  /// 완료 칸 줄들 전체 (`completedTasksOf`, 닫은 시각이 늦은 것부터).
  final List<MenuTaskRow> tasks;
  final void Function(String id) onReopen;

  /// 줄을 길게 누르거나 오른쪽 클릭했다 (선택 모드, ITEM-193).
  final void Function(String id)? onEnterSelection;

  @override
  State<CompletedCard> createState() => _CompletedCardState();
}

class _CompletedCardState extends State<CompletedCard> {
  int _limit = completedLoadMoreCount;
  bool _collapsed = false;

  @override
  Widget build(BuildContext context) {
    // 한도 + 1 개를 읽어 한도를 넘으면 「더 불러오기」 (§5.11.10).
    final read = widget.tasks.take(completedQueryCount(_limit) ?? 0).toList();
    final page = completedPage(read, _limit);
    return Semantics(
      label: str.a11yCompletedSection,
      container: true,
      explicitChildNodes: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: ColoredBox(
          color: Colors.white,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeaderTile(
                text: str.completedSectionTitle,
                count: widget.tasks.length,
                collapsed: _collapsed,
                onToggle: () => setState(() => _collapsed = !_collapsed),
              ),
              if (!_collapsed) ...[
                for (final task in page.items)
                  _CompletedRow(
                    key: ValueKey('done:${task.id}'),
                    task: task,
                    dateLabel: widget.dateLabelOf?.call(task),
                    onReopen: widget.onReopen,
                    onEnterSelection: widget.onEnterSelection,
                  ),
                if (page.hasMore)
                  Semantics(
                    container: true,
                    label: str.a11yLoadMore,
                    button: true,
                    onTap: () =>
                        setState(() => _limit += completedLoadMoreCount),
                    excludeSemantics: true,
                    child: TextButton(
                      onPressed: () =>
                          setState(() => _limit += completedLoadMoreCount),
                      child: const Text(str.completedLoadMore),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CompletedRow extends StatelessWidget {
  const _CompletedRow({
    super.key,
    required this.task,
    required this.onReopen,
    this.onEnterSelection,
    this.dateLabel,
  });

  final MenuTaskRow task;
  final String? dateLabel;
  final void Function(String id) onReopen;
  final void Function(String id)? onEnterSelection;

  @override
  Widget build(BuildContext context) {
    final enter = onEnterSelection;
    final row = Semantics(
      container: true,
      explicitChildNodes: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            children: [
              TaskCheckBox(
                title: task.title,
                color: const Color(0xFFABADAD),
                checked: true,
                completedRow: true,
                onTap: () => onReopen(task.id),
              ),
              Expanded(
                child: Semantics(
                  container: true,
                  label: task.title,
                  excludeSemantics: true,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      task.title,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        fontSize: 16,
                        color: doneRowColor,
                      ),
                    ),
                  ),
                ),
              ),
              if (dateLabel != null)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Semantics(
                    container: true,
                    label: dateLabel,
                    excludeSemantics: true,
                    child: Text(
                      dateLabel!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: doneRowColor,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (enter == null) {
      return row;
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onLongPress: () => enter(task.id),
      onSecondaryTap: () => enter(task.id),
      child: row,
    );
  }
}
