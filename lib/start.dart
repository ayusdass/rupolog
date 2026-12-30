import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Runs [start], and again after a moment if it fails: a phone that is busy,
/// as just after an update, may refuse something once.
Future<T> persistently<T>(Future<T> Function() start, {int tries = 4, Duration wait = const Duration(milliseconds: 700)}) async {
  for (var n = 1; ; n++) {
    try {
      return await start();
    } catch (e) {
      debugPrint('Startup failed, try $n: ${e.runtimeType}${e is PlatformException ? ' ${e.code}' : ''}');
      if (n == tries) rethrow;
      await Future<void>.delayed(wait * n);
    }
  }
}
