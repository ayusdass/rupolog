import 'package:expensetracker/start.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a start that fails for a moment is tried again', () async {
    var n = 0;
    final r = await persistently(() async => ++n < 3 ? throw PlatformException(code: 'busy') : 'open', wait: Duration.zero);
    expect((r, n), ('open', 3));
  });

  test('one that keeps failing says so in the end', () async {
    var n = 0;
    await expectLater(persistently(() async => throw StateError('${++n}'), wait: Duration.zero), throwsStateError);
    expect(n, 4);
  });
}
