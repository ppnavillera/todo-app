/// 화면 아래 안내: 글만 있는 알림과 복원 안내(흰 카드·검은 글자·`>`, `6-18`). 새 안내가 앞의 같은 종류를 바꾼다.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../core/rules/policies/policies.dart';

class NoticeCard {
  const NoticeCard(this.text, {this.onTap});

  final String text;

  /// 있으면 `>` 를 보이고 누를 수 있다.
  final VoidCallback? onTap;
}

/// 화면이 만들고 [dispose] 한다.
class ScreenNotices extends ChangeNotifier {
  String? _toast;
  NoticeCard? _card;
  Timer? _toastTimer;
  Timer? _cardTimer;

  String? get toast => _toast;
  NoticeCard? get card => _card;

  void showToast(String text) {
    _toastTimer?.cancel();
    _toast = text;
    _toastTimer = Timer(restoreNoticeDuration, () {
      _toast = null;
      notifyListeners();
    });
    notifyListeners();
  }

  void showCard(NoticeCard card) {
    _cardTimer?.cancel();
    _card = card;
    _cardTimer = Timer(restoreNoticeDuration, () {
      _card = null;
      notifyListeners();
    });
    notifyListeners();
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    _cardTimer?.cancel();
    super.dispose();
  }
}

/// 화면 `Stack` 맨 위에 둔다.
class NoticeLayer extends StatelessWidget {
  const NoticeLayer({super.key, required this.notices});

  final ScreenNotices notices;

  @override
  Widget build(BuildContext context) => Positioned(
    left: 24,
    right: 24,
    bottom: 24,
    child: ListenableBuilder(
      listenable: notices,
      builder: (context, _) {
        final toast = notices.toast;
        final card = notices.card;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (toast != null) _Toast(text: toast),
            if (toast != null && card != null) const SizedBox(height: 8),
            if (card != null) _Card(card: card),
          ],
        );
      },
    ),
  );
}

class _Toast extends StatelessWidget {
  const _Toast({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    label: text,
    excludeSemantics: true,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xE6323232),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, color: Colors.white),
        ),
      ),
    ),
  );
}

class _Card extends StatelessWidget {
  const _Card({required this.card});

  final NoticeCard card;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    button: card.onTap != null,
    label: card.text,
    onTap: card.onTap,
    excludeSemantics: true,
    child: Material(
      color: Colors.white,
      elevation: 8,
      shadowColor: popupShadowColor,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: card.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  card.text,
                  style: const TextStyle(fontSize: 15, color: popupTextColor),
                ),
              ),
              if (card.onTap != null) ...[
                const SizedBox(width: 10),
                const Icon(Icons.chevron_right, size: 18, color: _chevron),
              ],
            ],
          ),
        ),
      ),
    ),
  );

  static const Color _chevron = Color(0xFF9A9CA6);
}
