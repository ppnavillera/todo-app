import 'package:flutter/material.dart';

import '../../app/layout.dart';
import '../../app/screen_strings.dart' as str;
import '../../core/rules/list_rules/list_rules.dart';

/// 첨부 칸 (spec §5.8, ITEM-154, 4B-3 단계 5): 줄 = 종류 아이콘(이미지와 그 밖) + 파일 이름(최대 두 줄) + 크기. 썸네일은 없다 (H-j, Q138).
///
/// - 줄 전체가 열기 단추다 (`첨부 {파일 이름}`). 올리는 중 줄은 단추가 아니고 「올리는 중…」과 작은 진행 표시다 (`첨부 {파일 이름} 올리는 중`).
/// - 웹은 포인터가 올라오거나 눌릴 때·키보드 포커스가 올 때 [onPrefetch] 로 서명 주소를 미리 받게 한다 (H-g, 클릭 안에서 곧바로 새 탭을 열려고).
/// - 모양은 캡처가 없다 `[임시, Q129]`. 줄이 하나도 없으면 칸을 그리지 않는다 (부모가 정한다).
class AttachmentSection extends StatelessWidget {
  const AttachmentSection({
    super.key,
    required this.lines,
    required this.onOpen,
    required this.onPrefetch,
  });

  final List<AttachmentLine> lines;
  final void Function(String id) onOpen;
  final void Function(String id) onPrefetch;

  @override
  Widget build(BuildContext context) {
    if (lines.isEmpty) {
      return const SizedBox.shrink();
    }
    return Semantics(
      label: str.a11yAttachList,
      container: true,
      explicitChildNodes: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final line in lines)
            line.isUploading
                ? _UploadingRow(
                    key: ValueKey('attachment-${line.id}'),
                    line: line,
                  )
                : _OpenableRow(
                    key: ValueKey('attachment-${line.id}'),
                    line: line,
                    onOpen: () => onOpen(line.id),
                    onPrefetch: () => onPrefetch(line.id),
                  ),
        ],
      ),
    );
  }
}

IconData _iconOf(AttachmentLine line) {
  final mime = line.mimeType;
  return mime != null && attachmentIsImage(mime)
      ? Icons.image_outlined
      : Icons.insert_drive_file_outlined;
}

class _RowBody extends StatelessWidget {
  const _RowBody({required this.line, required this.trailing});

  final AttachmentLine line;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final size = line.size;
    final sub = line.isUploading
        ? str.attachUploadingText
        : (size == null ? null : formatFileSize(size));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: attachRowVerticalPadding),
      child: Row(
        children: [
          Icon(
            _iconOf(line),
            size: attachRowIconSize,
            color: const Color(0xFF6B6F76),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  line.fileName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: attachRowFontSize,
                    color: Color(0xFF222222),
                  ),
                ),
                if (sub != null)
                  Text(
                    sub,
                    style: const TextStyle(
                      fontSize: attachRowSubFontSize,
                      color: Color(0xFF8A8D93),
                    ),
                  ),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 12), trailing!],
        ],
      ),
    );
  }
}

class _OpenableRow extends StatelessWidget {
  const _OpenableRow({
    super.key,
    required this.line,
    required this.onOpen,
    required this.onPrefetch,
  });

  final AttachmentLine line;
  final VoidCallback onOpen;
  final VoidCallback onPrefetch;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: str.a11yAttachItem(line.fileName),
      button: true,
      onTap: onOpen,
      excludeSemantics: true,
      child: Listener(
        onPointerDown: (_) => onPrefetch(),
        child: InkWell(
          onTap: onOpen,
          onHover: (hovering) {
            if (hovering) {
              onPrefetch();
            }
          },
          onFocusChange: (focused) {
            if (focused) {
              onPrefetch();
            }
          },
          child: _RowBody(line: line, trailing: null),
        ),
      ),
    );
  }
}

class _UploadingRow extends StatelessWidget {
  const _UploadingRow({super.key, required this.line});

  final AttachmentLine line;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: str.a11yAttachUploading(line.fileName),
      container: true,
      excludeSemantics: true,
      child: _RowBody(
        line: line,
        trailing: const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }
}
