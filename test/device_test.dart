import 'dart:io';
import 'dart:ui';

import 'package:expensetracker/device.dart';
import 'package:expensetracker/receipt.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const reader = MethodChannel('google_mlkit_text_recognizer');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late File picture;

  Map<String, Object?> box(num l, num t, num r, num b) => {'left': l, 'top': t, 'right': r, 'bottom': b};
  Map<String, Object?> part(String text, Map<String, Object?> rect, String inner, List<Object> parts) => {
    'text': text,
    'rect': rect,
    'points': <Object>[],
    'recognizedLanguages': <String>[],
    'confidence': 1.0,
    'angle': 0.0,
    inner: parts,
  };

  setUp(() async {
    picture = File('${(await Directory.systemTemp.createTemp()).path}/shared.png');
    addTearDown(() => messenger.setMockMethodCallHandler(reader, null));
  });

  test('counts the shapes of an amount and deletes the picture', () async {
    // White on black: a ₹ with its two bars, which the reader missed, then three digits.
    final recorder = PictureRecorder(), canvas = Canvas(recorder)..drawColor(const Color(0xFF000000), BlendMode.src);
    for (final r in const [(40, 20, 12, 3), (40, 27, 12, 3), (47, 20, 3, 24), (56, 20, 12, 24), (72, 20, 12, 24), (88, 20, 12, 24)]) {
      canvas.drawRect(Rect.fromLTWH(r.$1 + 0, r.$2 + 0, r.$3 + 0, r.$4 + 0), Paint()..color = const Color(0xFFFFFFFF));
    }
    final image = await recorder.endRecording().toImage(200, 60);
    await picture.writeAsBytes((await image.toByteData(format: ImageByteFormat.png))!.buffer.asUint8List());
    messenger.setMockMethodCallHandler(reader, (call) async {
      if (call.method != 'vision#startTextRecognizer') return null;
      final rect = box(56, 20, 100, 44);
      final line = part('236', rect, 'elements', [part('236', rect, 'symbols', [])]);
      return {
        'text': '236',
        'blocks': [
          part('236', rect, 'lines', [line]),
        ],
      };
    });
    final lines = await PhoneDevice().readPicture(picture.path);
    expect((lines.single.text, lines.single.afterSign), ('236', 3));
    expect(readReceipt(lines, today: '2026-12-29').sure, isTrue);
    expect(picture.existsSync(), isFalse);
  });

  test('a picture that cannot be read is blank, and still deleted', () async {
    await picture.writeAsString('not a picture');
    expect(await PhoneDevice().readPicture(picture.path), isEmpty);
    expect(picture.existsSync(), isFalse);
    expect(await PhoneDevice().readPicture(picture.path), isEmpty, reason: 'already gone');
    expect(await PhoneDevice().readPicture(''), isEmpty, reason: 'could not be copied');
  });
}
