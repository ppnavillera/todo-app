import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_services.dart';
import '../../core/rules/list_rules/list_rules.dart';
import '../../core/rules/policies/policies.dart';
import '../../data/local/local_store.dart';

/// 받은편지함 최소 화면 (스프린트 1T, 문구는 Q30 임시). 정식 화면(반응형 틀·메뉴·정렬·상세)은 4단계.
///
/// 화면 데이터 = 로컬 DB (B-flutter §4.3). 제목 입력은 서버 응답을 기다리지 않고 바로 목록에 보인다.
/// 삭제 버튼은 **1T 임시**로 되돌리기 안내 없이 바로 R4 를 보낸다 (spec §5.11.7 과 다름, 6단계에서 00 §8.5 로 교체).
class InboxScreen extends ConsumerStatefulWidget {
  const InboxScreen({super.key});

  @override
  ConsumerState<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends ConsumerState<InboxScreen> {
  final _input = TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    // 화면 진입 (00 §8.1 당겨오는 때).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(syncSessionProvider).engine.screenEntered();
      }
    });
  }

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _add(LocalList? inbox) async {
    if (inbox == null) {
      return; // 받은편지함이 아직 로컬에 없으면 입력한 글을 지우지 않고 기다린다
    }
    final text = _input.text;
    if (quickInputBlockBlankTitle && text.trim().isEmpty) {
      return; // 빈 입력·공백만이면 만들지 않는다 (Q34)
    }
    // 앞뒤를 자르지 않고 그대로 저장한다.
    final id = await ref.read(syncSessionProvider).engine.createTask(text);
    if (id != null && mounted) {
      _input.clear();
      _focus.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(syncSessionProvider);
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      label: '받은편지함 화면',
      container: true,
      explicitChildNodes: true,
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: StreamBuilder<LocalList?>(
                stream: session.store.watchInbox(),
                builder: (context, inboxSnapshot) {
                  final inbox = inboxSnapshot.data;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                        child: Text(inbox?.name ?? '불러오는 중…', style: textTheme.titleLarge),
                      ),
                      _SyncErrorLine(store: session.store),
                      Expanded(child: _TaskList(inbox: inbox)),
                      _InputBar(
                        controller: _input,
                        focusNode: _focus,
                        enabled: inbox != null,
                        onAdd: () => unawaited(_add(inbox)),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SyncErrorLine extends StatelessWidget {
  const _SyncErrorLine({required this.store});

  final LocalStore store;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<String?>(
      stream: store.watchSyncError(),
      builder: (context, snapshot) {
        final code = snapshot.data;
        if (code == null) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Semantics(
            label: '동기화 오류',
            child: Text(code, key: const Key('sync-error'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        );
      },
    );
  }
}

class _TaskList extends ConsumerWidget {
  const _TaskList({required this.inbox});

  final LocalList? inbox;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = inbox;
    if (list == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final session = ref.watch(syncSessionProvider);
    return StreamBuilder<List<LocalTask>>(
      stream: session.store.watchTasks(list.id),
      builder: (context, snapshot) {
        // spec §5.11.2 공통 조건 「삭제 표시가 없고」 — 삭제 표시가 켜진 할 일은 뺀다 (원래 순서 유지).
        final tasks = withoutDeleted(snapshot.data ?? const <LocalTask>[], (t) => t.deletedAt);
        return Semantics(
          label: '할 일 목록',
          container: true,
          explicitChildNodes: true,
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            itemCount: tasks.length,
            itemBuilder: (context, index) => _TaskRow(task: tasks[index]),
          ),
        );
      },
    );
  }
}

class _TaskRow extends ConsumerWidget {
  const _TaskRow({required this.task});

  final LocalTask task;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 제목 노드와 삭제 버튼 노드가 하나로 합쳐지지 않게 행을 경계로 두고 각각 따로 둔다.
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Row(
          children: [
            // 행 본문의 접근성 이름 = 제목 그대로 (제목만 든 노드). 삭제 버튼은 별도 노드.
            Expanded(
              child: Semantics(
                container: true,
                label: task.title,
                excludeSemantics: true,
                child: Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(task.title)),
              ),
            ),
            Semantics(
              container: true,
              label: '${task.title} 삭제',
              button: true,
              onTap: () => unawaited(ref.read(syncSessionProvider).engine.deleteTask(task.id)),
              excludeSemantics: true,
              child: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () => unawaited(ref.read(syncSessionProvider).engine.deleteTask(task.id)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  const _InputBar({required this.controller, required this.focusNode, required this.enabled, required this.onAdd});

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool enabled;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              label: '새 할 일 제목',
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => onAdd(),
                decoration: InputDecoration(
                  label: const ExcludeSemantics(child: Text('새 할 일')),
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Semantics(
            label: '할 일 추가',
            button: true,
            enabled: enabled,
            onTap: enabled ? onAdd : null,
            excludeSemantics: true,
            child: FilledButton(onPressed: enabled ? onAdd : null, child: const Text('추가')),
          ),
        ],
      ),
    );
  }
}
