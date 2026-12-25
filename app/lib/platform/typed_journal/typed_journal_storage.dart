/// 치던 글의 임시 기록을 두는 저장소 (Q176, `data/sync/typed_journal.dart`). 플랫폼 분기는 이 폴더에서만 한다 (CLAUDE.md §3).
///
/// - 웹: `localStorage`(페이지가 닫히는 중에도 바로 적힌다) + Web Locks(살아 있는 탭의 기록을 건드리지 않는다).
///   둘 중 하나라도 없거나 막혀 있으면 null — 기록하지 않는다.
/// - 그 밖(안드로이드·VM): 늘 null. 앱이 뒤로 갈 때의 저장이 같은 일을 한다.
library;

export 'typed_journal_storage_stub.dart'
    if (dart.library.js_interop) 'web/typed_journal_storage_web.dart';
