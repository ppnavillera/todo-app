import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/attachment_lines.dart';

AttachmentRecord rec(
  String id,
  String taskId, {
  String created = '2026-11-10T09:00:00.000000Z',
  bool deleted = false,
  String name = 'a.png',
}) => AttachmentRecord(
  id: id,
  taskId: taskId,
  fileName: name,
  mimeType: 'image/png',
  size: 4,
  createdAt: created,
  isDeleted: deleted,
);

UploadingMark up(String id, String taskId, {String name = 'u.png'}) =>
    UploadingMark(id: id, taskId: taskId, fileName: name, size: 4);

/// §5.8 첨부 칸의 줄과 유효 첨부 수 (4B-3 R11, §5.2 빈 할 일 정리의 딸린 첨부).
void main() {
  group('§5.8 첨부 칸 줄', () {
    test('열 수 있는 줄은 올린 순서(같으면 id)이고 삭제 표시·다른 할 일의 행은 보이지 않는다', () {
      final lines = attachmentLines(
        taskId: 't1',
        rows: [
          rec('b', 't1', created: '2026-11-10T09:00:02.000000Z'),
          rec('a', 't1', created: '2026-11-10T09:00:01.000000Z'),
          rec('gone', 't1', deleted: true),
          rec('other', 't2'),
        ],
        uploading: const [],
      );
      expect([for (final l in lines) l.id], ['a', 'b']);
      expect(lines.every((l) => !l.isUploading), isTrue);
    });

    test(
      '§5.8 R11 올리는 중인 id 의 행은 열 수 있는 줄로 보이지 않고 올리는 중 줄 하나만 보인다 (같은 첨부가 줄 둘로 보이지 않는다)',
      () {
        final lines = attachmentLines(
          taskId: 't1',
          rows: [rec('x', 't1'), rec('y', 't1')],
          uploading: [up('x', 't1')],
        );
        expect(
          [for (final l in lines) (l.id, l.isUploading)],
          [('y', false), ('x', true)],
        );
      },
    );

    test('§5.8 올리는 중 줄은 시작한 순서로 열 수 있는 줄 뒤에 오고 다른 할 일의 올리는 중 줄은 보이지 않는다', () {
      final lines = attachmentLines(
        taskId: 't1',
        rows: [rec('a', 't1')],
        uploading: [up('u1', 't1'), up('u2', 't2'), up('u3', 't1')],
      );
      expect([for (final l in lines) l.id], ['a', 'u1', 'u3']);
      expect(
        lines.last.mimeType,
        'image/png',
        reason: '올리는 중 줄의 아이콘도 이름의 확장자로 가린다',
      );
    });
  });

  group('§5.8·§5.2 유효 첨부 수 V', () {
    test('삭제 표시 행은 세지 않고 올리는 중은 센다', () {
      expect(
        validAttachmentCount(
          taskId: 't1',
          rows: [rec('a', 't1'), rec('d', 't1', deleted: true)],
          uploading: [up('u', 't1')],
        ),
        2,
      );
    });

    test('같은 첨부가 행과 올리는 중에 함께 있으면 한 번만 센다 (R11)', () {
      expect(
        validAttachmentCount(
          taskId: 't1',
          rows: [rec('x', 't1')],
          uploading: [up('x', 't1')],
        ),
        1,
      );
    });

    test('다른 할 일의 첨부는 세지 않는다', () {
      expect(
        validAttachmentCount(
          taskId: 't1',
          rows: [rec('a', 't2')],
          uploading: [up('u', 't2')],
        ),
        0,
      );
    });
  });
}
