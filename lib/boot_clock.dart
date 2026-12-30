import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

final class _Timespec extends Struct {
  @Long()
  external int seconds;
  @Long()
  external int nanoseconds;
}

final _clockGettime = DynamicLibrary.process().lookupFunction<Int32 Function(Int32, Pointer<_Timespec>), int Function(int, Pointer<_Timespec>)>(
  'clock_gettime',
);

/// Time since the phone started, sleep included. Unlike the date and time,
/// nobody can set it to make the app think it was left only a moment ago.
Duration sinceBoot() {
  final t = calloc<_Timespec>();
  try {
    // CLOCK_BOOTTIME on Android, CLOCK_MONOTONIC on Apple systems.
    if (_clockGettime(Platform.isAndroid || Platform.isLinux ? 7 : 6, t) != 0) throw StateError('no system timer');
    return Duration(seconds: t.ref.seconds, microseconds: t.ref.nanoseconds ~/ 1000);
  } finally {
    calloc.free(t);
  }
}
