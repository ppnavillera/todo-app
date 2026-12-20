import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/platform/links/link_opener_plugin.dart';

/// §5.8 첨부 열기 포트 (4B-3 단계 3, C1·A21): 어떤 오류든 false 로 바꿔 화면까지 올리지 않는다. 주소를 오류·기록에 남기지 않는다.
void main() {
  final uri = Uri.parse(
    'https://example.test/storage/v1/object/sign/attachments/u/t/a?token=SECRET',
  );

  test('§5.8 열기가 true 면 그대로 true', () async {
    Uri? seen;
    final opener = PluginLinkOpener(
      launch: (u) async {
        seen = u;
        return true;
      },
    );
    expect(await opener.open(uri), isTrue);
    expect(seen, uri);
  });

  test('§5.8 열기가 false 면 false', () async {
    final opener = PluginLinkOpener(launch: (_) async => false);
    expect(await opener.open(uri), isFalse);
  });

  test(
    '§5.8 C1 안드로이드에서 열 앱이 없어 던지는 PlatformException(ACTIVITY_NOT_FOUND) 은 false 로 바뀐다(예외가 올라가지 않는다)',
    () async {
      final opener = PluginLinkOpener(
        launch: (_) async {
          throw PlatformException(
            code: 'ACTIVITY_NOT_FOUND',
            message: 'No Activity found to handle Intent { dat=$uri }',
          );
        },
      );
      expect(await opener.open(uri), isFalse);
    },
  );

  test('§5.8 그 밖의 어떤 오류도 false 로 삼킨다', () async {
    final opener = PluginLinkOpener(
      launch: (_) async => throw StateError('$uri'),
    );
    expect(await opener.open(uri), isFalse);
  });
}
