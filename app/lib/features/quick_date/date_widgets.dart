/// 날짜·반복·알림 화면이 함께 쓰는 조각: 탭, 창 틀, 창 아래 단추, 스위치, 선 그림 단추. 모양은 원본 캡처를 따른다.
library;

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import 'date_layout.dart';
import 'line_icons.dart';

/// 탭 하나. 고른 탭은 글 아래에 띄운 둥근 막대가 있다 (캡처 `30c`·`37`·`40`·`43b`).
class UnderlineTab extends StatelessWidget {
  const UnderlineTab({
    super.key,
    required this.name,
    required this.selected,
    required this.onTap,
    this.fontSize = 17,
    this.weight = FontWeight.w700,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
  });

  final String name;
  final bool selected;
  final VoidCallback onTap;
  final double fontSize;
  final FontWeight weight;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Semantics(
    // 감싼 창의 이름과 합쳐지지 않게 따로 둔다.
    container: true,
    label: name,
    button: true,
    selected: selected,
    onTap: onTap,
    excludeSemantics: true,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: padding,
        child: IntrinsicWidth(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                name,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: weight,
                  color: selected ? appPrimaryColor : dateFaintColor,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                height: 3,
                decoration: BoxDecoration(
                  color: selected ? appPrimaryColor : Colors.transparent,
                  borderRadius: BorderRadius.circular(1.5),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// 선 그림 단추. [name] 이 접근성 이름이고 [onTap] 이 null 이면 누를 수 없다.
class LineIconButton extends StatelessWidget {
  const LineIconButton(
    this.glyph, {
    super.key,
    required this.name,
    required this.onTap,
    this.color = popupTextColor,
    this.size = 22,
    this.width = 48,
  });

  final LineGlyph glyph;
  final String name;
  final VoidCallback? onTap;
  final Color color;
  final double size;
  final double width;

  @override
  Widget build(BuildContext context) => Semantics(
    // 감싼 창의 이름과 합쳐지지 않게 따로 둔다.
    container: true,
    label: name,
    button: true,
    enabled: onTap != null,
    onTap: onTap,
    excludeSemantics: true,
    child: InkResponse(
      onTap: onTap,
      radius: 22,
      child: SizedBox(
        width: width,
        height: 48,
        child: Center(
          child: LineIcon(
            glyph,
            size: size,
            color: onTap == null ? dateFaintColor : color,
          ),
        ),
      ),
    ),
  );
}

/// 흰 창 틀 (캡처 `33`·`35`·`40`·`41`: 좌우 21.5, 모서리 20). 띄울 때는 `barrierColor: popupScrimColor` 를 쓴다.
class DateDialog extends StatelessWidget {
  const DateDialog({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.white,
    surfaceTintColor: Colors.transparent,
    insetPadding: const EdgeInsets.symmetric(
      horizontal: dialogSideMargin,
      vertical: 24,
    ),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(dialogRadius),
    ),
    clipBehavior: Clip.antiAlias,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: dateDialogWidth),
      child: child,
    ),
  );
}

/// 창 아래의 글자 단추 (캡처 `33`: 큰 글자, 좁은 간격, 오른쪽). [leading] 은 왼쪽 아래.
class DialogActions extends StatelessWidget {
  const DialogActions({super.key, required this.actions, this.leading});

  /// (보이는 글, 누르면 할 일).
  final List<(String, VoidCallback)> actions;
  final Widget? leading;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 4, 14, 12),
    child: Row(
      children: [
        ?leading,
        const Spacer(),
        for (final (label, onTap) in actions)
          TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 40),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            onPressed: onTap,
            child: Text(
              label,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
            ),
          ),
      ],
    ),
  );
}

/// 원본의 스위치 줄 (캡처 `37`: 낮은 트랙 위에 큰 손잡이). 크기가 같은 Material 2 모양을 이 줄에만 쓴다.
/// 켠 모양의 색은 캡처에서 보지 못해 [추정].
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final bool value;

  /// null 이면 잠김.
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => Theme(
    data: ThemeData(
      useMaterial3: false,
      colorScheme: Theme.of(context).colorScheme,
      fontFamily: appFontFamily,
    ),
    child: SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: datePadding),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 16,
          color: onChanged == null ? dateFaintColor : popupTextColor,
        ),
      ),
      value: value,
      onChanged: onChanged,
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? appPrimaryColor
            : switchThumbColor,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? appPrimaryColor.withValues(alpha: 0.4)
            : switchTrackColor,
      ),
    ),
  );
}
