import 'dart:io' show sleep;

/// 안드로이드·VM: 현재 isolate 의 스레드를 [duration] 동안 멈춘다. CPU 를 쓰지 않는다.
void blockingPause(Duration duration) => sleep(duration);
