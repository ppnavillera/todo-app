import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'probe_db.dart';

/// 0단계 위험 확인: drift 웹 저장 (B-flutter.md §6, §7 "drift 웹 저장소가 브라우저마다 다르게 동작").
///
/// 웹은 sqlite3.wasm + drift_worker.js(web/ 폴더, tool/build_web_db_assets.sh)로 연다.
/// 화면을 열 때마다 "열림" 줄을 하나 쓰므로, 새로고침·탭 닫았다 열기 뒤에 줄이 남는지 본다.
/// 안드로이드에서도 같은 화면으로 앱을 껐다 켰을 때 남는지 볼 수 있다.
class DriftStorageProbePage extends StatefulWidget {
  const DriftStorageProbePage({super.key});

  @override
  State<DriftStorageProbePage> createState() => _DriftStorageProbePageState();
}

class _DriftStorageProbePageState extends State<DriftStorageProbePage> {
  final TextEditingController _input = TextEditingController(text: '한글 저장 확인');
  late final ProbeDb _db;

  String _implementation = kIsWeb ? '여는 중…' : 'SQLite 파일 (앱 문서 폴더)';
  String? _error;
  String? _lastAction;
  int _count = 0;
  List<ProbeNote> _notes = const [];

  @override
  void initState() {
    super.initState();
    _db = ProbeDb(
      driftDatabase(
        name: 'probe',
        web: DriftWebOptions(
          sqlite3Wasm: Uri.parse('sqlite3.wasm'),
          driftWorker: Uri.parse('drift_worker.js'),
          onResult: (result) {
            final missing = result.missingFeatures.isEmpty
                ? '없음'
                : result.missingFeatures.map((f) => f.name).join(', ');
            if (mounted) {
              setState(() {
                _implementation = '${result.chosenImplementation.name} · 빠진 브라우저 기능: $missing';
              });
            }
          },
        ),
      ),
    );
    _run('열림 기록 쓰기', () => _db.addNote('열림 ${_now()}', DateTime.now()));
  }

  @override
  void dispose() {
    _input.dispose();
    _db.close();
    super.dispose();
  }

  static String _now() {
    final t = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${t.month}/${t.day} ${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
  }

  /// [action] 을 돌리고 걸린 시간과 결과를 표시한 뒤 목록을 다시 읽는다.
  Future<void> _run(String label, Future<void> Function() action) async {
    final watch = Stopwatch()..start();
    try {
      await action();
      final count = await _db.countNotes();
      final notes = await _db.latestNotes();
      watch.stop();
      if (!mounted) {
        return;
      }
      setState(() {
        _error = null;
        _count = count;
        _notes = notes;
        _lastAction = '$label — ${watch.elapsedMilliseconds}ms';
      });
    } on Object catch (e) {
      if (!mounted) {
        return;
      }
      setState(() => _error = '$label 실패: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('0단계 · drift 저장 확인')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('저장소', style: theme.textTheme.titleMedium),
          SelectableText(_implementation),
          const SizedBox(height: 8),
          Text('줄 수 $_count${_lastAction == null ? '' : ' · 마지막: $_lastAction'}'),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: SelectableText(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ),
          const SizedBox(height: 16),
          TextField(
            controller: _input,
            decoration: const InputDecoration(labelText: '쓸 내용', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(
                onPressed: () => _run('한 줄 쓰기', () => _db.addNote(_input.text, DateTime.now())),
                child: const Text('한 줄 쓰기'),
              ),
              OutlinedButton(
                onPressed: () => _run('1000줄 쓰기', () => _db.addMany(1000, '대량', DateTime.now())),
                child: const Text('1000줄 쓰기'),
              ),
              OutlinedButton(
                onPressed: () => _run('다시 읽기', () async {}),
                child: const Text('다시 읽기'),
              ),
              OutlinedButton(
                onPressed: () => _run('모두 지우기', _db.clearNotes),
                child: const Text('모두 지우기'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text('최근 20줄 (새 것이 위)', style: theme.textTheme.titleMedium),
          for (final n in _notes)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Text('#${n.id}'),
              title: Text(n.body),
            ),
        ],
      ),
    );
  }
}
