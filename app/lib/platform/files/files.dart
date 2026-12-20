/// 파일 고르기 (spec §5.8 첨부). 화면·엔진은 [FilePickerPort] 만 알고, 실제 구현은 앱 시작 때 [createFilePicker] 가 만든다.
library;

import 'file_picker_plugin.dart';
import 'file_picker_port.dart';

export 'file_picker_port.dart';

/// 실제 시스템 파일 선택 창을 여는 고르기 포트.
FilePickerPort createFilePicker() => const PluginFilePicker();
