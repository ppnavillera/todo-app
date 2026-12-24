part of 'sync_engine.dart';

/// 첨부 올리기 전 판정 결과 (파일 선택 창·카드를 열기 **전**에 본다, 캡처 `27` 의 순서: 판정이 먼저).
enum AttachGate {
  /// 올릴 수 있다.
  allowed,

  /// 인터넷에 연결돼 있지 않다 (첨부는 온라인에서만, `attachmentOnlineOnly`, Q122 (1)).
  offline,

  /// 그 할 일의 첨부가 가득이다 (§5.8, Q7 결정 ②).
  perTaskLimit,

  /// 지난 24시간 업로드가 하루 한도에 닿았다 (§5.8, Q7 결정 ②).
  dailyLimit,

  /// 할 일이 없거나 휴지통에 있다.
  notFound,
}

/// 첨부 올리기의 결과 갈래.
enum AttachOutcome {
  /// 올렸다 (행 + 객체).
  uploaded,

  /// 파일 고르기를 취소했다 (아무 일도 없었다).
  cancelled,

  /// 인터넷 연결이 없다.
  offline,

  /// 할 일당 한도에 닿았다.
  perTaskLimit,

  /// 하루 한도에 닿았다.
  dailyLimit,

  /// 파일이 크기 한도를 넘는다 (서버 요청 0).
  tooLarge,

  /// 파일을 고르거나 읽지 못했다.
  readFailed,

  /// 올리기가 어디선가 실패했다 (보상으로 행을 지웠다).
  failed,

  /// 할 일이 없거나 휴지통에 있거나, 서버에 만들어지지 못했다.
  notFound,
}

/// 첨부 올리기 결과. 화면이 안내 문구를 고르는 데 쓰는 값만 싣는다.
class AttachResult {
  const AttachResult(
    this.outcome, {
    this.dailyLimit,
    this.maxBytes,
    this.attachmentId,
  });

  final AttachOutcome outcome;

  /// [AttachOutcome.dailyLimit] 일 때 문구의 「일일 첨부 파일 제한」 값 (로컬 한도 값에서 채운다). 모르면 null.
  final int? dailyLimit;

  /// [AttachOutcome.tooLarge] 일 때 이 요금제의 크기 한도(바이트).
  final int? maxBytes;

  /// 올라간 첨부의 ID ([AttachOutcome.uploaded]).
  final String? attachmentId;
}

/// 올리는 중인 첨부 하나 (메모리 표지). 행이 서버에 들어가기 전부터 올리기가 끝날 때까지 있다.
class UploadingAttachment {
  const UploadingAttachment({
    required this.id,
    required this.taskId,
    required this.fileName,
    required this.size,
    required this.startedAt,
  });

  final String id;
  final String taskId;
  final String fileName;
  final int size;
  final DateTime startedAt;

  UploadingMark get mark =>
      UploadingMark(id: id, taskId: taskId, fileName: fileName, size: size);
}

class _SignedUrl {
  const _SignedUrl(this.uri, this.taskId, this.at);

  final Uri uri;
  final String taskId;
  final DateTime at;
}

/// 엔진이 메모리에만 들고 있는 첨부 상태: 올리는 중 표지와 서명 주소 보관. 서명 주소는 어디에도 기록하지 않는다 (A24).
class _AttachmentState {
  final Map<String, UploadingAttachment> uploading = {};

  /// 올리기는 성공했는데 서버 행을 아직 로컬에 받지 못한 첨부 (§5.2). 화면에는 「올리는 중」으로 보이지 않지만 빈 할 일 정리와 한도 판정은
  /// 딸린 첨부로 센다. 서버 R6(`p_empty_task_only`)는 제목·본문만 보므로 앱이 막는다. 그 id 의 행이나 묘비가 로컬에 들어오면 뺀다.
  /// 메모리에만 둔다: 정리 대상은 메모리의 「이 상세에서 만든 행」뿐이라 앱을 다시 켜면 대상이 아니다.
  final Map<String, UploadingAttachment> unconfirmed = {};

  /// 올리기에 실패해 되돌린 첨부의 id. 당겨오기·실시간이 올리는 동안 넣은 행이 있으면, 올리는 중 표지가 내려간 뒤에 로컬에서 지운 것이
  /// 화면에 닿아 그 사이에 끝난 첨부처럼 보인다 (A26). 화면은 이 id 의 행을 그리지 않는다. id 는 올릴 때마다 새로라 비우지 않아도 겹치지 않는다.
  final Set<String> discarded = {};
  final StreamController<List<UploadingAttachment>> changes =
      StreamController<List<UploadingAttachment>>.broadcast();
  final Map<String, _SignedUrl> urls = {};

  /// 받는 중인 서명 요청 (같은 첨부를 포인터·클릭이 잇달아 불러도 요청은 하나).
  final Map<String, Future<Uri?>> pendingUrls = {};

  void emit() {
    if (!changes.isClosed) {
      changes.add(List.unmodifiable(uploading.values));
    }
  }

  void dispose() {
    unconfirmed.clear();
    discarded.clear();
    urls.clear();
    pendingUrls.clear();
    unawaited(changes.close());
  }
}

/// 한도를 모를 때(아직 `plan_limits` 를 못 읽었다) 로컬 판정이 막지 않도록 쓰는 큰 값. 서버 T6 가 판정한다.
const int _limitUnknown = 0x7fffffff;

/// 첨부 올리기·열기 (spec §5.8·§4.7, 00 §5.3·§2.2, 4B-3 단계 4). 첨부는 **온라인에서만** 올린다 (Q122 (1)): 쓰기 대기열이 아니라
/// 원격에 곧바로 쓰고 실패 보상만 대기열(`delete_row`)에 넣는다.
extension SyncEngineAttachment on SyncEngine {
  /// 올리는 중인 첨부들 (메모리 표지). 바뀔 때마다 [uploadingChanges] 가 새 목록을 내보낸다.
  List<UploadingAttachment> get uploadingAttachments =>
      List.unmodifiable(_attachmentState.uploading.values);

  Stream<List<UploadingAttachment>> get uploadingChanges =>
      _attachmentState.changes.stream;

  /// 올리기에 실패해 되돌린 첨부인가. 로컬 행 지켜보기가 아직 옛 목록이어도 줄을 그리지 않는 데 쓴다.
  bool isDiscardedAttachment(String id) =>
      _attachmentState.discarded.contains(id);

  Future<bool> _online() async {
    final probe = _isOnline;
    if (probe == null) {
      return true;
    }
    try {
      return await probe();
    } on Object {
      return true;
    }
  }

  /// 첨부 수에 넣을 메모리 표지: 올리는 중 + 올렸지만 행을 아직 못 받은 것. 로컬 행([records])이 들어온 것은 여기서 뺀다.
  List<UploadingAttachment> _heldAttachments(List<AttachmentRecord> records) {
    final unconfirmed = _attachmentState.unconfirmed;
    for (final record in records) {
      unconfirmed.remove(record.id);
    }
    return [..._attachmentState.uploading.values, ...unconfirmed.values];
  }

  /// 이 할 일의 로컬 판정 재료 (모두 로컬 DB 와 메모리 표지에서 읽는다, 서버 요청 없음).
  Future<
    ({
      bool isPro,
      int validCount,
      int uploadsInWindow,
      int? perTaskLimit,
      int? dailyLimit,
      int? serverMaxBytes,
    })
  >
  _attachmentFacts(String taskId) async {
    final rows = await _store.allRows('attachments');
    final records = [for (final row in rows) AttachmentRecord.fromRow(row)];
    final held = _heldAttachments(records);
    final seen = {for (final row in records) row.id};
    // 지난 24시간 업로드 수: 삭제 표시 행도 센다(서버 T6 와 같다) + 아직 로컬 행이 없는 첨부(올리는 중·행을 못 받은 것).
    final times = <DateTime>[
      for (final row in records)
        if (_tryParseMicros(row.createdAt) case final micros?)
          DateTime.fromMicrosecondsSinceEpoch(micros, isUtc: true),
      for (final item in held)
        if (!seen.contains(item.id)) item.startedAt,
    ];
    final perTask = await _limitOf('max_attachments');
    final daily = await _limitOf('max_uploads_per_day');
    final bytes = await _limitOf('max_attachment_bytes');
    final isPro = perTask.isPro;
    return (
      isPro: isPro,
      validCount: validAttachmentCount(
        taskId: taskId,
        rows: records,
        uploading: [for (final item in held) item.mark],
      ),
      uploadsInWindow: attachmentUploadsInWindow(times, _clock.now()),
      perTaskLimit: isPro ? perTask.pro : perTask.free,
      dailyLimit: isPro ? daily.pro : daily.free,
      serverMaxBytes: isPro ? bytes.pro : bytes.free,
    );
  }

  static int? _tryParseMicros(String text) {
    try {
      return parseTimestampMicros(text);
    } on FormatException {
      return null;
    }
  }

  /// 선택 창·카드를 열기 **전**의 판정 (캡처 `27`: 판정이 선택 창보다 먼저): 연결 → 할 일 → 할 일당 한도 → 하루 한도 순서.
  Future<AttachGate> attachGate(String taskId) async {
    if (attachmentOnlineOnly && !await _online()) {
      return AttachGate.offline;
    }
    final task = await _store.getRow('tasks', taskId);
    if (task == null || task['deleted_at'] != null) {
      return AttachGate.notFound;
    }
    // 서버에 없는 남은 할 일에는 붙일 수 없다: 파일 고르기 전에 막는다 (3C 4.2-4).
    if ((await keptTaskIds()).contains(taskId)) {
      return AttachGate.notFound;
    }
    final facts = await _attachmentFacts(taskId);
    return switch (checkAttachmentAllowed(
      isPro: facts.isPro,
      validCount: facts.validCount,
      uploadsInWindow: facts.uploadsInWindow,
      perTaskLimit: facts.perTaskLimit ?? _limitUnknown,
      dailyLimit: facts.dailyLimit ?? _limitUnknown,
    )) {
      AttachmentBlock.none => AttachGate.allowed,
      AttachmentBlock.perTask => AttachGate.perTaskLimit,
      AttachmentBlock.daily => AttachGate.dailyLimit,
    };
  }

  /// 판정 결과를 안내에 쓸 수 있는 모양으로: 올릴 수 있으면 null, 아니면 막은 이유(하루 한도면 한도 값 포함). 서버 요청 없음.
  Future<AttachResult?> attachBlock(String taskId) async {
    final gate = await attachGate(taskId);
    if (gate == AttachGate.allowed) {
      return null;
    }
    return _gateResult(gate, await _attachmentFacts(taskId));
  }

  /// 파일 하나를 고르고 올린다 (ITEM-154 step 1·3, 00 §5.3). 순서:
  /// 판정(연결·한도) → 고르기(취소면 끝) → 크기 검사 → 그 할 일이 서버에 있을 때까지 기다림 → **행을 서버에 먼저 넣기**(T6 한도) →
  /// 객체 올리기 → 서버 행을 읽어 로컬에 넣기. 어디서든 실패하면 로컬 행을 지우고 `delete_row` 를 대기열에 넣고 객체 지우기를 한 번 시도한다
  /// (완전 삭제라 하루 업로드가 소진되지 않는다, `attachmentFailureHardDeletes`). 올리는 중 상세를 닫아도 이 흐름은 계속된다.
  Future<AttachResult> attachFile(
    String taskId,
    FilePickerPort picker,
    PickKind kind,
  ) async {
    final gate = await attachGate(taskId);
    if (gate != AttachGate.allowed) {
      return _gateResult(gate, await _attachmentFacts(taskId));
    }
    PickedFile? picked;
    try {
      picked = await picker.pick(kind);
    } on Object {
      unawaited(picker.clearTemporaryFiles());
      return const AttachResult(AttachOutcome.readFailed);
    }
    if (picked == null) {
      return const AttachResult(AttachOutcome.cancelled);
    }
    try {
      return await _uploadPicked(taskId, picked);
    } finally {
      unawaited(picker.clearTemporaryFiles());
    }
  }

  AttachResult _gateResult(
    AttachGate gate,
    ({
      bool isPro,
      int validCount,
      int uploadsInWindow,
      int? perTaskLimit,
      int? dailyLimit,
      int? serverMaxBytes,
    })
    facts,
  ) {
    return switch (gate) {
      AttachGate.offline => const AttachResult(AttachOutcome.offline),
      AttachGate.perTaskLimit => const AttachResult(AttachOutcome.perTaskLimit),
      AttachGate.dailyLimit => AttachResult(
        AttachOutcome.dailyLimit,
        dailyLimit: facts.dailyLimit,
      ),
      AttachGate.notFound => const AttachResult(AttachOutcome.notFound),
      AttachGate.allowed => const AttachResult(AttachOutcome.failed),
    };
  }

  Future<AttachResult> _uploadPicked(String taskId, PickedFile picked) async {
    // 고르는 동안 다른 올리기가 끝났을 수 있어 한도·크기는 고른 뒤에 다시 본다 (서버 요청 없음).
    final facts = await _attachmentFacts(taskId);
    final block = checkAttachmentAllowed(
      isPro: facts.isPro,
      validCount: facts.validCount,
      uploadsInWindow: facts.uploadsInWindow,
      perTaskLimit: facts.perTaskLimit ?? _limitUnknown,
      dailyLimit: facts.dailyLimit ?? _limitUnknown,
    );
    if (block != AttachmentBlock.none) {
      return _gateResult(
        block == AttachmentBlock.perTask
            ? AttachGate.perTaskLimit
            : AttachGate.dailyLimit,
        facts,
      );
    }
    if (!attachmentSizeAllowed(
      sizeBytes: picked.size,
      isPro: facts.isPro,
      serverMaxBytes: facts.serverMaxBytes,
    )) {
      return AttachResult(
        AttachOutcome.tooLarge,
        maxBytes: attachmentMaxBytes(
          isPro: facts.isPro,
          serverMaxBytes: facts.serverMaxBytes,
        ),
      );
    }
    // 올리는 중 표지는 파일을 읽기 전에 단다: 읽기·할 일이 서버에 닿기를 기다리는 동안 상세가 닫혀도 빈 할 일 정리가 이 첨부를 센다 (4B-3 A31).
    final id = _newId();
    final path = attachmentStoragePath(userId, taskId, id);
    final mime = attachmentMimeType(picked.name);
    _attachmentState.uploading[id] = UploadingAttachment(
      id: id,
      taskId: taskId,
      fileName: picked.name,
      size: picked.size,
      startedAt: _clock.now(),
    );
    _attachmentState.emit();
    final Uint8List bytes;
    try {
      bytes = await picked.readBytes();
    } on Object {
      _endUploading(id);
      return const AttachResult(AttachOutcome.readFailed);
    }
    if (!await _awaitTaskOnServer(taskId)) {
      _endUploading(id);
      return const AttachResult(AttachOutcome.notFound);
    }

    // 행 먼저 (T6 한도 검사, 00 §5.3). 대기열을 거치지 않고 지금 원격에 직접 쓰고 결과를 기다린다.
    try {
      await _remote.insertRow('attachments', {
        'id': id,
        'task_id': taskId,
        'file_name': picked.name,
        'mime_type': mime,
        'size': picked.size,
        'storage_path': path,
      });
    } on RemoteException catch (e) {
      if (!e.isNetwork && errorCodeOf(e) == ErrorCode.limitExceeded) {
        // 서버가 한도로 거절했다 (로컬이 모르던 한도): 행이 생기지 않았으므로 보상이 필요 없다. 문구는 V13 규칙으로 가른다.
        _endUploading(id);
        final detail = limitDetailOf(e);
        final byServer = attachmentBlockFromServerLimit(
          validCount: facts.validCount,
          perTaskLimit: facts.perTaskLimit ?? _limitUnknown,
          dailyLimit: facts.dailyLimit ?? _limitUnknown,
          detailsLimit: detail?.limit,
        );
        return byServer == AttachmentBlock.perTask
            ? const AttachResult(AttachOutcome.perTaskLimit)
            : AttachResult(
                AttachOutcome.dailyLimit,
                dailyLimit: facts.dailyLimit,
              );
      }
      // 시간 초과 같은 네트워크 오류는 서버에 닿았을 수 있다: 같은 id 로 지우기를 보낸다(0행이어도 안전).
      await _compensateAttachment(id, path);
      return const AttachResult(AttachOutcome.failed);
    }

    try {
      await _remote.uploadAttachmentObject(path, bytes, mime);
    } on RemoteException {
      await _compensateAttachment(id, path);
      return const AttachResult(AttachOutcome.failed);
    }

    // 올리기 성공: 서버가 정한 `created_at`·`version` 이 든 행을 읽어 로컬에 넣는다. 읽는 사이 지워졌으면(서버에 없음) 넣지도 세지도 않는다.
    var stored = false;
    try {
      stored = await _storeServerRows(
        seq: 0,
        mark: await _deletionsMark(),
        rereadIfOlder: false,
        read: (_) async => [
          (
            table: 'attachments',
            id: id,
            row: await _remote.fetchRow('attachments', id),
          ),
        ],
      );
    } on RemoteException {
      stored = false;
    }
    if (!stored) {
      // 읽지 못했다: 행은 서버에 있으므로 당겨오기가 가져온다. 그때까지는 올린 첨부로 계속 센다.
      _attachmentState.unconfirmed[id] = _attachmentState.uploading[id]!;
      unawaited(pull());
    }
    _endUploading(id);
    return AttachResult(AttachOutcome.uploaded, attachmentId: id);
  }

  void _endUploading(String id) {
    if (_attachmentState.uploading.remove(id) != null) {
      _attachmentState.emit();
    }
  }

  /// 올리기 실패 보상 (ITEM-154 step 3, 00 §5.3): 로컬 행과 올리는 중 표지를 지우고, 완전 삭제를 대기열에 넣고, 객체 지우기를 한 번 시도한다
  /// (실패는 무시 — 고아 객체는 알려진 한계). 객체 지우기는 기다리지 않는다(느린 네트워크가 안내를 늦추지 않게).
  Future<void> _compensateAttachment(String id, String path) async {
    // 표지를 내려 화면이 다시 그려지기 전에 적어 둔다.
    _attachmentState.discarded.add(id);
    await _store.transaction(() async {
      await _store.deleteRow('attachments', id);
      if (attachmentFailureHardDeletes) {
        await _store.enqueue(
          kind: queueDeleteRow,
          rowIds: [id],
          payload: {'table': 'attachments', 'id': id},
        );
      }
    });
    _endUploading(id);
    _afterWrite();
    unawaited(_removeObjectQuietly(path));
  }

  Future<void> _removeObjectQuietly(String path) async {
    try {
      await _remote.removeAttachmentObjects([path]);
    } on Object {
      // 지우기는 최선이다. 객체가 남아도 행이 없으니 보이지 않는다.
    }
  }

  /// 그 할 일의 쓰기(넣기)가 서버에 닿을 때까지 기다린다 (`attachments.task_id` 는 외래 키이자 RLS 검사 대상이다). 새 할 일은 상세를 열 때
  /// 대기열로 만들기 때문에 아직 서버에 없을 수 있다 (4B-2 H-b). 닿지 못하면(거절·시간 초과) false.
  Future<bool> _awaitTaskOnServer(String taskId) async {
    Future<bool?> inspect() async {
      final task = await _store.getRow('tasks', taskId);
      if (task == null) {
        return false;
      }
      final inserts = [
        for (final entry in await _store.queueEntries())
          if (entry.kind == queueInsertTask && entry.rowIds.contains(taskId))
            entry,
      ];
      if (inserts.any((entry) => !entry.isPending)) {
        return false;
      }
      return inserts.isEmpty ? true : null;
    }

    final done = Completer<bool>();
    final timer = _scheduler.after(
      const Duration(milliseconds: remoteRequestTimeoutMs),
      () {
        if (!done.isCompleted) {
          done.complete(false);
        }
      },
    );
    Future<void> check() async {
      final verdict = await inspect();
      if (verdict != null && !done.isCompleted) {
        done.complete(verdict);
      }
    }

    final subscription = _store.watchQueue().listen((_) => unawaited(check()));
    unawaited(check());
    unawaited(flush(force: true));
    try {
      return await done.future;
    } finally {
      timer.cancel();
      await subscription.cancel();
    }
  }

  // ── 열기: 서명 주소 (00 §2.2, Q122 (4)·(6), Q131) ────────────────────

  /// 미리 받아 둔(아직 쓸 수 있는) 서명 주소. 없으면 null. **동기 조회**다: 웹은 클릭 안에서 `await` 없이 곧바로 열어야 새 탭이 막히지 않는다.
  Uri? cachedAttachmentUri(String attachmentId) {
    final cached = _attachmentState.urls[attachmentId];
    if (cached == null) {
      return null;
    }
    final age = _clock.now().difference(cached.at);
    if (age >= const Duration(milliseconds: attachmentSignedUrlReuseMs)) {
      _attachmentState.urls.remove(attachmentId);
      return null;
    }
    return cached.uri;
  }

  /// 서명 주소를 받아 둔다 (웹이 포인터가 올라오거나 눌릴 때·키보드 포커스가 올 때 미리 부른다). 쓸 수 있는 것이 있으면 새로 받지 않는다.
  /// 받지 못하면(행이 없음·객체가 없음·네트워크) null — 오류·주소를 기록하지 않는다.
  Future<Uri?> signedAttachmentUri(String attachmentId) {
    final cached = cachedAttachmentUri(attachmentId);
    if (cached != null) {
      return Future<Uri?>.value(cached);
    }
    final pending = _attachmentState.pendingUrls[attachmentId];
    if (pending != null) {
      return pending;
    }
    final request = _requestAttachmentUri(attachmentId);
    _attachmentState.pendingUrls[attachmentId] = request;
    return request.whenComplete(() {
      _attachmentState.pendingUrls.remove(attachmentId);
    });
  }

  Future<Uri?> _requestAttachmentUri(String attachmentId) async {
    final row = await _store.getRow('attachments', attachmentId);
    final path = row?['storage_path'];
    if (row == null ||
        path is! String ||
        path.isEmpty ||
        row['deleted_at'] != null) {
      return null;
    }
    try {
      final url = await _remote.createAttachmentUrl(
        path,
        attachmentSignedUrlSeconds,
      );
      final uri = Uri.parse(url);
      _attachmentState.urls[attachmentId] = _SignedUrl(
        uri,
        '${row['task_id']}',
        _clock.now(),
      );
      return uri;
    } on Object {
      return null;
    }
  }

  /// 첨부를 연다: 서명 주소(미리 받은 것이 있으면 그것, 없으면 지금 받는다)를 [opener] 로 연다. 열었으면 true, 열 수 없으면 false(화면이 안내한다).
  /// 미리 받은 주소가 있으면 `await` 없이 곧바로 [opener] 를 불러 웹의 사용자 동작 안에서 새 탭이 열린다.
  Future<bool> openAttachment(String attachmentId, LinkOpenerPort opener) {
    final cached = cachedAttachmentUri(attachmentId);
    if (cached != null) {
      return opener.open(cached);
    }
    return _signThenOpen(attachmentId, opener);
  }

  Future<bool> _signThenOpen(String attachmentId, LinkOpenerPort opener) async {
    final uri = await signedAttachmentUri(attachmentId);
    return uri != null && await opener.open(uri);
  }

  /// 이 할 일의 서명 주소 보관을 버린다 (상세를 닫을 때).
  void discardAttachmentUris(String taskId) {
    _attachmentState.urls.removeWhere((_, value) => value.taskId == taskId);
  }

  /// 이 할 일에 딸린 첨부 수 (삭제 표시 아닌 행 + 올리는 중 + 올렸지만 행을 아직 못 받은 것). 빈 할 일 정리 판정이 쓴다 (§5.2, 4B-3 A31).
  Future<int> taskAttachmentCount(String taskId) async {
    final records = [
      for (final row in await _store.allRows('attachments'))
        AttachmentRecord.fromRow(row),
    ];
    return validAttachmentCount(
      taskId: taskId,
      rows: records,
      uploading: [for (final item in _heldAttachments(records)) item.mark],
    );
  }
}
