import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../app/layout.dart';
import '../../app/unsaved_texts.dart';
import '../../data/local/local_store.dart';
import '../../data/remote/remote.dart';
import '../../data/sync/sync_engine.dart';
import '../common/move_sheet.dart';
import '../list_edit/list_edit_screen.dart';
import '../menu/menu_data.dart';

/// 「이동」 창 (spec §5.11.11 [확인], ITEM-152, 6A A96, 캡처 `18`)을 로컬 행에 이어 연다. 지금 목록은 파란 ✓ 로 보이고
/// 고를 수 없다. 보관한 목록은 나오지 않는다. 고른 목록의 ID 를 돌려준다 (닫으면 null).
///
/// 「+ 목록 추가」는 메뉴의 「목록 추가」 화면을 연다. 만든 목록은 로컬과 대기열에 들어간 뒤에 돌려줘 이동보다 먼저 보낸다.
/// 창 안의 폴더 접기는 창에만 있고 메뉴의 접힘을 바꾸지 않는다.
Future<String?> showMoveDialog(
  BuildContext context, {
  required SyncEngine engine,
  required LocalStore store,
  required String? currentListId,
  DraftSlot Function(String key)? draftOf,
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  barrierColor: popupScrimColor,
  constraints: const BoxConstraints(maxWidth: popupSheetMaxWidth),
  builder: (sheetContext) => StreamBuilder<List<JsonRow>>(
    stream: store.watchRows('lists'),
    builder: (_, lists) => StreamBuilder<List<JsonRow>>(
      stream: store.watchRows('list_groups'),
      builder: (_, groups) => MoveSheet(
        lists: [
          for (final row in lists.data ?? const <JsonRow>[])
            if (row['deleted_at'] == null) MenuModel.listRowOf(row),
        ],
        groups: [
          for (final row in groups.data ?? const <JsonRow>[])
            if (row['deleted_at'] == null) MenuModel.groupRowOf(row),
        ],
        currentListId: currentListId,
        onAddList: () async {
          Future<String>? created;
          await showListEditor(
            sheetContext,
            engine: engine,
            store: store,
            draftOf: draftOf,
            onCreated: (id) => created = id,
          );
          return created == null ? null : await created;
        },
      ),
    ),
  ),
);
