/// 죽은 페이지가 남긴 치던 글([TypedJournal])을 기존 저장 경로로 저장한다 (Q176).
///
/// - 행의 값이 이 글을 치던 때의 값(또는 이 기기가 저장하려던 값)일 때만 저장한다. 다른 곳에서 바뀌었거나 지워졌으면 덮어쓰거나
///   되살리지 않고, 글은 보관하고(00 §8.3 `held`) 「다른 기기에서 바뀜」 을 알린다.
/// - 저장은 `autosave` 가 아닌 일반 수정이다: 당겨오기가 낡았어도 version 충돌에서 서버의 값이 남는다.
library;

import '../../core/rules/list_rules/editable.dart';
import '../../core/rules/policies/policies.dart';
import '../local/local_store.dart';
import 'sync_engine.dart';
import 'typed_journal.dart';

/// **당겨오기에 성공한 뒤에만 부른다**: 로컬의 값이 서버의 값이어야 다른 곳의 변경을 알아본다.
/// 더하지 못한 「항목 추가」 글은 [checklistAddDrafts] 에 넣어 상세를 열면 칸에 보이게 한다.
Future<void> replayTypedText({
  required TypedJournal journal,
  required SyncEngine engine,
  required LocalStore store,
  required Map<String, String> checklistAddDrafts,
}) => journal.replayGone((entries, done) async {
  // 대기열에 남은 이 기기의 수정을 먼저 보낸다: 같은 행에 수정이 둘 쌓이면 앞의 것이 version 충돌로 지고 뒤의 것은 견주지
  // 않고 나간다. 충돌이면 여기서 서버의 값이 로컬에 남아 아래에서 알아본다.
  await engine.flush(force: true);

  // 할 일 하나의 제목·본문은 한 번의 수정으로 보낸다: 둘로 나누면 앞의 version 충돌 뒤에 뒤의 것이 견주지 않고 나간다.
  final texts = <String, Map<String, TypedEntry>>{};
  for (final entry in entries) {
    if (entry.slot == titleSlot || entry.slot == contentSlot) {
      (texts[entry.taskId] ??= {})[entry.slot] = entry;
    }
  }

  Future<({bool exists, bool blocked, Object? kind})> stateOf(
    String taskId,
  ) async {
    final task = await store.getRow('tasks', taskId);
    if (task == null) {
      return (exists: false, blocked: true, kind: null);
    }
    final list = await store.getRow('lists', '${task['list_id']}');
    final block = editBlock(
      inTrash: task['deleted_at'] != null,
      listClosed: list?['is_closed'] == true,
    );
    return (exists: true, blocked: block != EditBlock.none, kind: task['kind']);
  }

  Future<void> notRestored(
    TypedEntry entry,
    String table,
    String rowId,
    String field,
  ) async {
    if (entry.text.trim().isNotEmpty) {
      await engine.holdTypedText(table, rowId, {field: entry.text});
    }
    done(entry);
  }

  for (final MapEntry(key: taskId, value: fields) in texts.entries) {
    final state = await stateOf(taskId);
    final task = await store.getRow('tasks', taskId);
    final changes = <String, Object?>{};
    final applied = <TypedEntry>[];
    for (final MapEntry(key: field, value: entry) in fields.entries) {
      final current = '${task?[field] ?? ''}';
      if (state.exists && current == entry.text) {
        done(entry);
      } else if (state.blocked || !entry.bases.contains(current)) {
        await notRestored(entry, 'tasks', taskId, field);
      } else {
        changes[field] = entry.text;
        applied.add(entry);
      }
    }
    if (changes.isNotEmpty) {
      await engine.updateTask(taskId, changes);
      applied.forEach(done);
    }
  }

  for (final entry in entries) {
    final itemId = entry.itemId;
    final addId = entry.addId;
    if (itemId != null) {
      final value = entry.text.trim();
      if (value.isEmpty) {
        done(entry); // 비운 칸으로 항목을 지우지 않는다
        continue;
      }
      // 그 항목의 수정이 아직 남아 있으면(보내지 못함) 덧쌓지 않고 다음에 다시 한다.
      if ((await store.queueEntries()).any(
        (e) =>
            e.isPending &&
            e.kind == queueUpdateRow &&
            e.payload['id'] == itemId,
      )) {
        continue;
      }
      final state = await stateOf(entry.taskId);
      final item = await store.getRow('checklist_items', itemId);
      final gone = item == null || item['deleted_at'] != null;
      final current = '${item?['title'] ?? ''}';
      if (!gone && current == value) {
        done(entry);
      } else if (gone ||
          state.blocked ||
          state.kind != 'checklist' ||
          !entry.bases.contains(current)) {
        await notRestored(entry, 'checklist_items', itemId, 'title');
      } else {
        await engine.renameChecklistItem(itemId, value);
        done(entry);
      }
    } else if (addId != null) {
      // 그 ID 의 행이 있으면 이미 더한 것이다 (지웠어도 다시 만들지 않는다).
      if (await store.getRow('checklist_items', addId) != null ||
          entry.text.trim().isEmpty) {
        done(entry);
        continue;
      }
      final state = await stateOf(entry.taskId);
      if (state.blocked || state.kind != 'checklist') {
        await notRestored(entry, 'checklist_items', addId, 'title');
        continue;
      }
      if (closingAddsTypedChecklistItem) {
        final (result, _) = await engine.addChecklistItem(
          entry.taskId,
          entry.text,
          id: addId,
        );
        if (result == AddItemResult.added) {
          done(entry);
          continue;
        }
        if (result != AddItemResult.limitReached) {
          continue;
        }
        engine.noticeChecklistLimit();
      }
      // 칸에 남긴다: 상세를 열면 보이고, 고치거나 지우면 기록도 따라간다. 옛 열쇠의 줄은 옮겼으므로 지운다.
      if (journal.adoptAdd(entry)) {
        checklistAddDrafts.putIfAbsent(entry.taskId, () => entry.text);
      }
      done(entry);
    }
  }
});
