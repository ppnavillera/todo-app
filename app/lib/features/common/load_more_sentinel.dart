/// 「아래로 내리면 더 불러온다」(F13 2): 게으른 목록의 맨 끝에 두면, 그 자리가 만들어질 때 한 번 [onVisible] 을 부른다.
/// 한도가 늘 때마다 다시 부르려면 `key` 에 한도를 넣는다.
library;

import 'package:flutter/material.dart';

class LoadMoreSentinel extends StatefulWidget {
  const LoadMoreSentinel({super.key, required this.onVisible});

  final VoidCallback onVisible;

  @override
  State<LoadMoreSentinel> createState() => _LoadMoreSentinelState();
}

class _LoadMoreSentinelState extends State<LoadMoreSentinel> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.onVisible();
      }
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox(height: 1);
}
