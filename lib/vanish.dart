import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'colours.dart';

/// Can turn its child to dust that blows away, after which its space closes.
class Vanish extends StatefulWidget {
  const Vanish({super.key, required this.child});
  final Widget child;

  @override
  State<Vanish> createState() => VanishState();
}

class VanishState extends State<Vanish> with SingleTickerProviderStateMixin {
  final _child = GlobalKey();
  late final _time = AnimationController(vsync: this, duration: const Duration(milliseconds: 950));
  ui.Image? _picture;
  Size _size = Size.zero;

  /// Completes when nothing is left to see. At once if animations are off.
  Future<void> go() async {
    if (_picture != null || MediaQuery.disableAnimationsOf(context)) return;
    final it = _child.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    HapticFeedback.lightImpact();
    setState(() {
      _size = it.size;
      _picture = it.toImageSync(pixelRatio: _Dust.sharpness);
    });
    await _time.forward().orCancel.catchError((Object _) {}); // left before the end
  }

  @override
  void dispose() {
    _time.dispose();
    _picture?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final picture = _picture;
    if (picture == null) return RepaintBoundary(key: _child, child: widget.child);
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _time,
        builder: (_, _) => SizedBox(
          width: _size.width,
          height: _size.height * (1 - const Interval(.5, 1, curve: Curves.easeOutCubic).transform(_time.value)),
          child: CustomPaint(painter: _Dust(picture, _size, math.min(1, _time.value / .9), [teal, dark ? const Color(0xFFC9F7EA) : const Color(0xFF3DB8A6)])),
        ),
      ),
    );
  }
}

/// The picture cut into grains, which leave one after another from the left.
/// Some glitter in the app's own colours.
class _Dust extends CustomPainter {
  _Dust(this.picture, this.size, this.time, this.glitter);
  final ui.Image picture;
  final Size size;
  final double time;
  final List<Color> glitter;
  static const sharpness = 2.0, _grain = 2.5;

  @override
  void paint(Canvas canvas, Size _) {
    final across = (size.width / _grain).ceil(), down = (size.height / _grain).ceil(), chance = math.Random(7);
    final places = Float32List(across * down * 4), pieces = Float32List(across * down * 4), fades = Int32List(across * down);
    // Points by colour and by how bright they are, from 1 to 4.
    final bright = {
      for (final c in glitter) c: [for (var n = 0; n < 5; n++) <Offset>[]],
    };
    for (var i = 0; i < across * down; i++) {
      final x = i % across * _grain, y = i ~/ across * _grain, a = chance.nextDouble(), b = chance.nextDouble();
      final t = ((time - x / size.width * .4 - a * .12) / .48).clamp(0.0, 1.0), gone = t * t;
      final scale = (1 - gone * .55) / sharpness;
      final at = Offset(x + gone * (12 + 40 * a), y - gone * (4 + 30 * b) + math.sin(t * 3 + a * 6) * 2.5 * t);
      places
        ..[i * 4] = scale
        ..[i * 4 + 2] = at.dx
        ..[i * 4 + 3] = at.dy;
      if (i % 7 == 0) bright[glitter[i ~/ 7 % glitter.length]]![(math.sin(math.pi * t) * 4).round()].add(at);
      pieces
        ..[i * 4] = x * sharpness
        ..[i * 4 + 1] = y * sharpness
        ..[i * 4 + 2] = math.min(x + _grain, size.width) * sharpness
        ..[i * 4 + 3] = math.min(y + _grain, size.height) * sharpness;
      fades[i] = ((1 - gone) * 255).round() << 24 | 0xFFFFFF;
    }
    // Without smoothing, or thin lines show between grains still in place.
    canvas.drawRawAtlas(picture, places, pieces, fades, BlendMode.modulate, null, Paint()..isAntiAlias = false);
    bright.forEach((color, levels) {
      for (var n = 1; n < 5; n++) {
        canvas.drawPoints(
          ui.PointMode.points,
          levels[n],
          Paint()
            ..color = color.withValues(alpha: n / 5)
            ..strokeWidth = 1.5
            ..strokeCap = StrokeCap.round,
        );
      }
    });
  }

  @override
  bool shouldRepaint(_Dust old) => old.time != time || old.picture != picture;
}
