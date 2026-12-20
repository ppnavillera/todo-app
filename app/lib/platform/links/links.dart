/// 주소 열기 (spec §5.8 첨부 열기). 화면·엔진은 [LinkOpenerPort] 만 알고, 실제 구현은 앱 시작 때 [createLinkOpener] 가 만든다.
library;

import 'link_opener_plugin.dart';
import 'link_opener_port.dart';

export 'link_opener_port.dart';

/// 실제로 주소를 여는 포트.
LinkOpenerPort createLinkOpener() => const PluginLinkOpener();
