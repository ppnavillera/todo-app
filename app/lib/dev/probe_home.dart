import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'drift_storage_probe.dart';
import 'foreground_service_probe.dart';
import 'hangul_input_probe.dart';
import 'notification_probe.dart';

/// 0단계 위험 확인 화면 모음 (B-flutter.md §6 0단계). 확인이 끝나면 `lib/dev/` 째로 지운다.
class ProbeHomePage extends StatelessWidget {
  const ProbeHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('할일앱 · 0단계 위험 확인')),
      body: ListView(
        children: [
          _ProbeTile(
            title: '한글 입력',
            subtitle: '조합 중 글자·띄어쓰기·백스페이스·엔터로 저장 (웹·안드로이드)',
            icon: Icons.keyboard,
            page: (_) => const HangulInputProbePage(),
          ),
          _ProbeTile(
            title: 'drift 저장',
            subtitle: '새로고침·다시 열기 뒤에도 남는지 (웹 중심, 안드로이드도 됨)',
            icon: Icons.storage,
            page: (_) => const DriftStorageProbePage(),
          ),
          _ProbeTile(
            title: '알림·정확한 알람',
            subtitle: kIsWeb ? '안드로이드 전용' : '알림 권한, 정확한 알람 권한, 예약 알림',
            icon: Icons.notifications_active_outlined,
            page: (_) => const NotificationProbePage(),
          ),
          _ProbeTile(
            title: '포그라운드 서비스',
            subtitle: kIsWeb ? '안드로이드 전용' : '1초마다 바뀌는 진행 알림, 일시정지·재개·끝내기',
            icon: Icons.timer_outlined,
            page: (_) => const ForegroundServiceProbePage(),
          ),
        ],
      ),
    );
  }
}

class _ProbeTile extends StatelessWidget {
  const _ProbeTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.page,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final WidgetBuilder page;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: page)),
    );
  }
}
