import 'package:todo_app/data/sync/typed_journal.dart';

/// 가짜 브라우저 저장소: 여러 「페이지」가 같은 [JournalDisk] 를 본다. [JournalDisk.gone] 에 넣은 페이지만 죽은 것이다.
class JournalDisk {
  final Map<String, String> data = {};
  final Set<String> alive = {};
  int _pages = 0;

  /// 쓰기가 실패하게 한다 (저장 공간 부족).
  bool full = false;

  FakeJournalStorage open() {
    final page = FakeJournalStorage(this, 'p${++_pages}');
    alive.add(page.pageId);
    return page;
  }

  /// 페이지가 죽었다 (새로 고침·탭 닫기·창 닫기): 저장소는 남는다.
  void kill(FakeJournalStorage page) => alive.remove(page.pageId);
}

class FakeJournalStorage implements JournalStorage {
  FakeJournalStorage(this.disk, this.pageId);

  final JournalDisk disk;

  @override
  final String pageId;

  @override
  List<String> keys() => disk.data.keys.toList();

  @override
  String? read(String key) => disk.data[key];

  @override
  void write(String key, String value) {
    if (disk.full) {
      throw StateError('full');
    }
    disk.data[key] = value;
  }

  @override
  void remove(String key) => disk.data.remove(key);

  @override
  void release() => disk.alive.remove(pageId);

  @override
  Future<void> whenGone(String pageId, Future<void> Function() action) async {
    if (!disk.alive.contains(pageId)) {
      await action();
    }
  }
}
