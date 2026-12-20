/// 첨부 칸에 보이는 줄 — spec.md §5.8, 4B-3 R11. 순수 Dart.
///
/// 열 수 있는 줄(삭제 표시가 아닌 서버 행)과 올리는 중 줄(메모리 표지)을 합쳐 한 목록으로 만든다. **올리는 중인 첨부의 행은 열 수 있는
/// 줄로 보이지 않는다**: 같은 기기가 자기 행 insert 의 실시간 신호로 그 행을 올리기가 끝나기 전에 당겨올 수 있어, 그 행을 그대로 보이면 같은
/// 첨부가 줄 둘(올리는 중 + 열 수 있는 줄)로 보이고 올리다 실패하면 열리지 않는 줄이 잠깐 열 수 있는 줄로 보인다.
library;

import 'attachment_mime.dart';

/// 로컬 `attachments` 행에서 줄 계산에 필요한 값.
class AttachmentRecord {
  const AttachmentRecord({
    required this.id,
    required this.taskId,
    required this.fileName,
    required this.mimeType,
    required this.size,
    required this.createdAt,
    required this.isDeleted,
  });

  /// 로컬 `attachments` 행(JSON 모양)에서 만든다.
  factory AttachmentRecord.fromRow(Map<String, Object?> row) =>
      AttachmentRecord(
        id: '${row['id']}',
        taskId: '${row['task_id']}',
        fileName: '${row['file_name'] ?? ''}',
        mimeType: row['mime_type'] as String?,
        size: (row['size'] as num?)?.toInt(),
        createdAt: '${row['created_at'] ?? ''}',
        isDeleted: row['deleted_at'] != null,
      );

  final String id;
  final String taskId;
  final String fileName;
  final String? mimeType;
  final int? size;

  /// 서버 시각 문자열 (같은 모양끼리 글자 순서가 시각 순서다).
  final String createdAt;
  final bool isDeleted;
}

/// 올리는 중인 첨부의 표지(메모리).
class UploadingMark {
  const UploadingMark({
    required this.id,
    required this.taskId,
    required this.fileName,
    required this.size,
  });

  final String id;
  final String taskId;
  final String fileName;
  final int size;
}

/// 첨부 칸의 줄 하나.
class AttachmentLine {
  const AttachmentLine({
    required this.id,
    required this.fileName,
    required this.mimeType,
    required this.size,
    required this.isUploading,
  });

  final String id;
  final String fileName;
  final String? mimeType;
  final int? size;

  /// true 면 열 수 없는 「올리는 중」 줄.
  final bool isUploading;
}

/// [taskId] 의 첨부 칸 줄: 열 수 있는 줄(올린 순서) 뒤에 올리는 중 줄(시작한 순서). 올리는 중 id 의 행은 열 수 있는 줄에서 뺀다.
List<AttachmentLine> attachmentLines({
  required String taskId,
  required Iterable<AttachmentRecord> rows,
  required Iterable<UploadingMark> uploading,
}) {
  final mine = [
    for (final mark in uploading)
      if (mark.taskId == taskId) mark,
  ];
  final uploadingIds = {for (final mark in uploading) mark.id};
  final openable =
      [
        for (final row in rows)
          if (row.taskId == taskId &&
              !row.isDeleted &&
              !uploadingIds.contains(row.id))
            row,
      ]..sort((a, b) {
        final byTime = a.createdAt.compareTo(b.createdAt);
        return byTime != 0 ? byTime : a.id.compareTo(b.id);
      });
  return [
    for (final row in openable)
      AttachmentLine(
        id: row.id,
        fileName: row.fileName,
        mimeType: row.mimeType,
        size: row.size,
        isUploading: false,
      ),
    for (final mark in mine)
      AttachmentLine(
        id: mark.id,
        fileName: mark.fileName,
        mimeType: attachmentMimeType(mark.fileName),
        size: mark.size,
        isUploading: true,
      ),
  ];
}

/// §5.8 이 할 일의 유효 첨부 수 V = 삭제 표시가 아닌 행 + 올리는 중(행이 아직 로컬에 없는 것). 같은 첨부는 한 번만 센다. 빈 할 일 정리의 「딸린 첨부 수」도 이 값이다.
int validAttachmentCount({
  required String taskId,
  required Iterable<AttachmentRecord> rows,
  required Iterable<UploadingMark> uploading,
}) {
  final counted = <String>{};
  for (final row in rows) {
    if (row.taskId == taskId && !row.isDeleted) {
      counted.add(row.id);
    }
  }
  for (final mark in uploading) {
    if (mark.taskId == taskId) {
      counted.add(mark.id);
    }
  }
  return counted.length;
}
