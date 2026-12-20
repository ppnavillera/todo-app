import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';

void main() {
  group('§4.7 첨부 mime_type 은 확장자 표로 정한다 (A19 ⑬, Q130 [추정])', () {
    const table = {
      'a.png': 'image/png',
      'a.jpg': 'image/jpeg',
      'a.jpeg': 'image/jpeg',
      'a.gif': 'image/gif',
      'a.webp': 'image/webp',
      'a.pdf': 'application/pdf',
      'a.txt': 'text/plain',
      'A.PNG': 'image/png',
      '사진 한 장.JPG': 'image/jpeg',
      'noext': 'application/octet-stream',
      'a.unknown': 'application/octet-stream',
      'a.tar.gz': 'application/octet-stream',
      '.png': 'application/octet-stream',
      'a.': 'application/octet-stream',
      '': 'application/octet-stream',
    };
    for (final entry in table.entries) {
      test(
        '§4.7 「${entry.key}」 → ${entry.value}',
        () => expect(attachmentMimeType(entry.key), entry.value),
      );
    }

    test('§4.7 이미지 첨부 판정은 image/ 로 시작하는 mime_type 이다', () {
      expect(attachmentIsImage('image/png'), isTrue);
      expect(attachmentIsImage('application/pdf'), isFalse);
      expect(attachmentIsImage('application/octet-stream'), isFalse);
    });
  });

  group('§4.7 formatFileSize (A19 ⑭)', () {
    const table = {
      0: '0 B',
      1023: '1023 B',
      1024: '1.0 KB',
      1536: '1.5 KB',
      1048576: '1.0 MB',
      10485760: '10.0 MB',
      1048575: '1023.9 KB',
    };
    for (final entry in table.entries) {
      test(
        '§4.7 ${entry.key} B → ${entry.value}',
        () => expect(formatFileSize(entry.key), entry.value),
      );
    }
  });
}
