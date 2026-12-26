import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/draft_rows.dart';
import 'package:todo_app/app/unsaved_texts.dart';
import 'package:todo_app/core/rules/quick_add/draft.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart' show JsonRow;

/// 첫 읽기를 붙잡거나 실패시킨다.
class _SlowStore extends DriftLocalStore {
  _SlowStore() : super(AppDatabase(NativeDatabase.memory()));

  Completer<void>? hold;
  bool fail = false;

  @override
  Future<Map<String, JsonRow>> drafts() async {
    final gate = hold;
    hold = null;
    if (gate != null) {
      await gate.future;
      if (fail) {
        throw StateError('disk');
      }
    }
    return super.drafts();
  }
}

/// 앱이 꺼져도 남는 저장 전 글의 적기·읽기 (spec §5.5·§5.7, E5·Q235, 사람 결정 2026-12-26).
void main() {
  late _SlowStore store;
  late List<Future<void>> writes;

  setUp(() {
    store = _SlowStore();
    writes = [];
  });
  tearDown(() => store.close());

  DraftRows rows({bool enabled = true}) =>
      DraftRows(store, enabled: enabled, track: writes.add);

  Future<UnsavedTexts> loaded([UnsavedTexts? into]) async {
    await Future.wait(writes);
    final texts = into ?? UnsavedTexts();
    await rows().load(texts);
    await Future.wait(writes); // 모아 적는 것은 [DraftRows.load] 가 돌아온 뒤에 끝난다
    return texts;
  }

  test('§5.5 저장 전 글은 쓰기 대기열에 나오지 않고 보류 중인 행도 만들지 않는다', () async {
    await store.applyDrafts(
      put: {
        'add:t1': {'text': '계란'},
      },
    );
    expect(await store.queueEntries(), isEmpty);
    expect(await store.pendingRowIds(), isEmpty);
    expect(await visibleSyncError(store), isNull);
    await store.applyDrafts(
      put: {
        'add:t1': {'text': '우유'},
      },
    );
    expect(await store.drafts(), {
      'add:t1': {'text': '우유'},
    });
    await store.applyDrafts(remove: ['add:t1']);
    expect(await store.drafts(), isEmpty);
  });

  test('§5.5 더하는 중인 글은 보낸 순서로, 칸의 글은 그 뒤에 합친다', () async {
    rows()
      ..sendingItem('t1', 'a', '계란')
      ..sendingItem('t1', 'b', '우유')
      ..itemField('t1', '빵');
    expect((await loaded()).checklistAdd, {'t1': '계란 우유 빵'});
    expect(await store.drafts(), {
      'add:t1': {'text': '계란 우유 빵'},
    }, reason: '한 줄로 모은다');
  });

  test('§5.5 이미 더해진 항목의 「더하는 중」 줄은 버린다', () async {
    await store.putRow('checklist_items', {
      'id': 'a',
      'task_id': 't1',
      'user_id': 'u',
      'title': '계란',
      'sort_order': 1,
      'is_checked': false,
      'version': 1,
      'created_at': '2026-11-10T09:00:00.000000Z',
      'updated_at': '2026-11-10T09:00:00.000000Z',
      'changed_at': '2026-11-10T09:00:00.000000Z',
    });
    rows().sendingItem('t1', 'a', '계란');
    expect((await loaded()).checklistAdd, isEmpty);
    expect(await store.drafts(), isEmpty);
  });

  test('§5.5 「더하는 중」의 글이 칸의 글 안에 들어 있어도 따로 남긴다', () async {
    rows()
      ..sendingItem('t1', 'a', '우유')
      ..itemField('t1', '우유 두 팩');
    expect((await loaded()).checklistAdd, {'t1': '우유 우유 두 팩'});
  });

  test('§5.5 돌려놓기는 칸의 줄 쓰기와 「더하는 중」 지우기가 함께다', () async {
    rows()
      ..sendingItem('t1', 'a', '계란')
      ..itemReturned('t1', 'a', '계란 우유');
    await Future.wait(writes);
    expect(await store.drafts(), {
      'add:t1': {'text': '계란 우유'},
    });
  });

  test('§5.7 같은 실행에서 넘겨받은 글이 적어 둔 것보다 먼저다', () async {
    rows()
      ..itemField('t1', '적어 둔 글')
      ..quick({
        'general': {'text': '적어 둔 글'},
      });
    final memory = UnsavedTexts()
      ..checklistAdd['t1'] = '새 글'
      ..quickAdd.keep(QuickAddDraftKey.general, '새 글');
    final texts = await loaded(memory);
    expect(texts.checklistAdd['t1'], '새 글');
    expect(texts.quickAdd.restore(QuickAddDraftKey.general), '새 글');
  });

  test('§5.5 Q235 하위 할 일 창의 글은 부모와 함께 되살린다', () async {
    rows().quick({
      'subtask': {'text': '우유', 'parent': 'p1', 'title': '장보기'},
    });
    final texts = await loaded();
    expect(texts.quickAdd.restore(QuickAddDraftKey.subtask), '우유');
    expect(texts.quickAdd.restoreOrigin(QuickAddDraftKey.subtask), (
      parentId: 'p1',
      title: '장보기',
    ));
  });

  test('§5.5 지웠으면(로그아웃) 늦게 온 것도 적지 않는다. 실패하면 다시 적는다', () async {
    final r = rows()..itemField('t1', '계란');
    await Future.wait(writes);
    r.erase();
    await Future.wait(writes);
    r.itemField('t1', '늦은 실패');
    await Future.wait(writes);
    expect(await store.drafts(), isEmpty);
    r
      ..resume()
      ..itemField('t1', '우유');
    await Future.wait(writes);
    expect(await store.drafts(), isNotEmpty);
  });

  test('§5.5 치던 글 기록이 있는 곳에서는 적지도 읽지도 않는다', () async {
    final r = rows(enabled: false)
      ..itemField('t1', '계란')
      ..sendingItem('t1', 'a', '우유');
    await Future.wait(writes);
    expect(await store.drafts(), isEmpty);
    await store.applyDrafts(
      put: {
        'add:t1': {'text': '계란'},
      },
    );
    final texts = UnsavedTexts();
    await r.load(texts);
    expect(texts.checklistAdd, isEmpty);
  });

  group('§5.5 읽는 동안의 쓰기', () {
    Map<String, JsonRow> texts(Map<String, JsonRow> rows) => {
      for (final MapEntry(:key, :value) in rows.entries)
        key: {'text': value['text']},
    };

    Future<(DraftRows, UnsavedTexts, Completer<void>, Future<Set<String>>)>
    loading() async {
      await Future.wait(writes);
      final r = rows();
      final into = UnsavedTexts();
      into.quickAdd.save = r.quick;
      final gate = store.hold = Completer<void>();
      return (r, into, gate, r.load(into));
    }

    test('읽는 동안 보낸 줄이 지난 실행의 같은 열쇠를 덮지 않는다', () async {
      rows().quick({
        'general:send:1': {'text': '지난 글'},
      });
      final (r, into, gate, done) = await loading();
      r.quick({
        'general:send:1': {'text': '새 글'},
        'general': null,
      });
      gate.complete();
      await done;
      await Future.wait(writes);
      expect(into.quickAdd.restore(QuickAddDraftKey.general), '지난 글');
      expect(texts(await store.drafts()), {
        'quick:general:send:1': {'text': '새 글'},
        'quick:general': {'text': '지난 글'},
      });
    });

    test('읽는 중에 로그아웃하면 되살리지도 다시 적지도 않는다', () async {
      rows().itemField('t1', '계란');
      final (r, into, gate, done) = await loading();
      r
        ..itemField('t1', '우유')
        ..erase();
      await Future.wait(writes);
      gate.complete();
      await done;
      await Future.wait(writes);
      expect(into.checklistAdd, isEmpty);
      expect(await store.drafts(), isEmpty);
    });

    test('읽지 못하면 읽는 동안의 「지움」이 적어 둔 줄을 지우지 않는다', () async {
      rows()
        ..itemField('t1', '계란')
        ..quick({
          'general': {'text': '지난 글'},
        });
      store.fail = true;
      final (r, into, gate, done) = await loading();
      r
        ..itemField('t1', '')
        ..quick({'general': null})
        ..itemField('t2', '우유');
      final failed = expectLater(done, throwsStateError);
      gate.complete();
      await failed;
      await Future.wait(writes);
      expect(texts(await store.drafts()), {
        'add:t1': {'text': '계란'},
        'quick:general': {'text': '지난 글'},
        'add:t2': {'text': '우유'},
      });
    });

    test('다른 계정이 들어온 뒤의 읽기는 지난 줄만 버리고 지금 친 것은 둔다', () async {
      rows().itemField('t1', '남의 글');
      await Future.wait(writes);
      final r = rows();
      final gate = store.hold = Completer<void>();
      final into = UnsavedTexts();
      final done = r.load(into, discard: true);
      r.itemField('t2', '내 글');
      gate.complete();
      await done;
      await Future.wait(writes);
      expect(into.checklistAdd, isEmpty);
      expect(texts(await store.drafts()), {
        'add:t2': {'text': '내 글'},
      });
    });
  });
}
