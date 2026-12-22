import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../app/layout.dart';
import '../../app/screen_strings.dart' as str;
import '../../platform/files/file_picker_port.dart';

/// ⋮ 「첨부」의 창 (spec §5.8, 원본 캡처 `28` [확인: 원본 화면]): 화면 **가운데** 대화상자에 제목 「첨부」, 줄 「사진 선택」·「파일」,
/// 오른쪽 아래 「취소」. 입력 막대의 📎 는 이 창이 아니라 단추 위 카드를 연다. 줄을 둘만 두는 것과 넓은 폭에서도 같은 창인 것은 [추정].
///
/// 고른 갈래를 돌려주고, 「취소」·바깥 누름·Esc·뒤로가기로 닫으면 null (아무 일 없음). 한도·오프라인 판정은 부르는 쪽이 **먼저** 한다.
Future<PickKind?> showAttachDialog(BuildContext context) =>
    showDialog<PickKind>(
      context: context,
      barrierColor: popupScrimColor,
      builder: (_) => const _AttachDialog(),
    );

class _AttachDialog extends StatelessWidget {
  const _AttachDialog();

  @override
  Widget build(BuildContext context) {
    final navigator = Navigator.of(context);
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: attachDialogInset,
        vertical: attachDialogInset,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(popupSheetTopRadius),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: popupDialogMaxWidth),
        child: SingleChildScrollView(
          key: const Key('attach-dialog'),
          padding: const EdgeInsets.only(
            top: attachDialogTopPadding,
            bottom: attachDialogBottomPadding,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: attachDialogSidePadding,
                ),
                child: Text(
                  str.attachDialogTitle,
                  style: TextStyle(
                    fontSize: attachDialogTitleFontSize,
                    fontWeight: FontWeight.w700,
                    color: popupTextColor,
                  ),
                ),
              ),
              const SizedBox(height: attachDialogTitleGap),
              _row(
                str.attachCardPhoto,
                Icons.image_outlined,
                () => navigator.pop(PickKind.image),
              ),
              _row(
                str.attachCardFile,
                Icons.folder_outlined,
                () => navigator.pop(PickKind.any),
              ),
              const SizedBox(height: attachDialogActionGap),
              Padding(
                padding: const EdgeInsets.only(
                  right: attachDialogActionRightPadding,
                ),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Semantics(
                    label: str.dialogCancel,
                    button: true,
                    onTap: navigator.pop,
                    excludeSemantics: true,
                    child: TextButton(
                      onPressed: navigator.pop,
                      child: const Text(
                        str.dialogCancel,
                        style: TextStyle(
                          fontSize: attachDialogTextFontSize,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(String label, IconData icon, VoidCallback onTap) => Semantics(
    label: label,
    button: true,
    onTap: onTap,
    excludeSemantics: true,
    child: InkWell(
      onTap: onTap,
      child: SizedBox(
        height: attachDialogRowHeight,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: attachDialogSidePadding,
          ),
          child: Row(
            children: [
              Icon(icon, color: popupTextColor),
              const SizedBox(width: attachDialogIconGap),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: attachDialogTextFontSize,
                    color: popupTextColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
