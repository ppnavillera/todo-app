import 'package:flutter/widgets.dart';

import 'app/app.dart';
import 'dev/foreground_service_probe.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  initForegroundServiceProbe();
  runApp(const TodoApp());
}
