import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import 'colours.dart';
import 'icons.dart';

export 'colours.dart';

/// One corner for every card.
const cardRadius = 22.0;

/// From this window width the tabs are at the side, as on a computer.
const wideFrom = 700.0;
bool isWide(BuildContext context) => MediaQuery.sizeOf(context).width >= wideFrom;

/// The space beside a page's contents, which stay a readable width.
double sideSpace(double width, {double most = 680}) => math.max(16, (width - most) / 2);

TextStyle type(double size, {int weight = 400, Color? color, double tight = 0, double? height}) => TextStyle(
  fontFamily: 'Inter',
  fontSize: size,
  fontWeight: FontWeight.values[weight ~/ 100 - 1],
  fontVariations: [FontVariation('wght', weight.toDouble())],
  letterSpacing: size * tight,
  height: height,
  color: color ?? navy,
);

ThemeData appTheme() => ThemeData(
  fontFamily: 'Inter',
  scaffoldBackgroundColor: mist,
  colorScheme: ColorScheme.fromSeed(
    seedColor: const Color(0xFF00766C),
    brightness: dark ? Brightness.dark : Brightness.light,
    primary: teal,
    onSurface: navy,
    surface: paper,
    error: red,
  ),
  // Read anew while a panel is open, so it changes with the rest.
  bottomSheetTheme: BottomSheetThemeData(modalBackgroundColor: sheetPaper),
  splashFactory: NoSplash.splashFactory,
  // Android's default follows a back swipe even under the lock screen.
  pageTransitionsTheme: PageTransitionsTheme(
    builders: {...const PageTransitionsTheme().builders, TargetPlatform.android: const FadeForwardsPageTransitionsBuilder()},
  ),
  textSelectionTheme: TextSelectionThemeData(cursorColor: teal),
);

class AppIcon extends StatelessWidget {
  const AppIcon(this.name, {super.key, this.size = 30, this.color, this.stroke = 1.8});
  final String name;
  final double size, stroke;

  /// Teal unless given.
  final Color? color;

  @override
  Widget build(BuildContext context) => SvgPicture.string(
    '<svg viewBox="0 0 24 24" fill="none" stroke="#000" stroke-width="$stroke" stroke-linecap="round" stroke-linejoin="round">${iconPaths[name]}</svg>',
    width: size,
    height: size,
    colorFilter: ColorFilter.mode(color ?? teal, BlendMode.srcIn),
    excludeFromSemantics: true,
  );
}

/// Changes height smoothly with its contents.
class Grow extends StatelessWidget {
  const Grow({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSize(
    // Not zero, which AnimatedSize cannot do.
    duration: Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 1 : 260),
    curve: Curves.easeOutCubic,
    alignment: Alignment.topCenter,
    child: child,
  );
}

/// Whether amounts are shown as dots, for the whole app.
class HideAmounts extends InheritedNotifier<ValueNotifier<bool>> {
  const HideAmounts({super.key, required super.notifier, required super.child});
  static ValueNotifier<bool>? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<HideAmounts>()?.notifier;
}

String withoutAmounts(String text) => text.replaceAll(RegExp(r'[+−]?₹[\d,]+(\.\d+)?'), '₹••••');

/// Text about money, with its amounts as dots when they are hidden.
String shown(BuildContext context, String text) => HideAmounts.of(context)?.value ?? false ? withoutAmounts(text) : text;

/// Every tappable thing: a tiny press and release, and a stable touch target.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.onTap, required this.child, this.semanticLabel, this.radius = 18, this.decoration = const BoxDecoration()});
  final VoidCallback? onTap;
  final Widget child;
  final String? semanticLabel;
  final double radius;

  /// Drawn behind, and pressed together with the rest.
  final Decoration decoration;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  var _down = false;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final body = widget.semanticLabel == null ? widget.child : ExcludeSemantics(child: widget.child);
    return Semantics(
      button: true,
      enabled: widget.onTap != null,
      label: widget.semanticLabel,
      child: AnimatedScale(
        scale: _down && !still ? 0.965 : 1,
        // Down at once, then back with a little spring.
        duration: still ? Duration.zero : Duration(milliseconds: _down ? 90 : 240),
        curve: _down ? Curves.easeOut : Curves.easeOutBack,
        child: DecoratedBox(
          decoration: widget.decoration,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: widget.onTap,
              onHighlightChanged: (v) => setState(() => _down = v),
              borderRadius: BorderRadius.circular(widget.radius),
              highlightColor: const Color(0x14FFFFFF),
              hoverColor: Colors.transparent,
              focusColor: teal.withValues(alpha: dark ? .25 : .15),
              child: body,
            ),
          ),
        ),
      ),
    );
  }
}

class IconAction extends StatelessWidget {
  const IconAction(this.icon, {super.key, required this.label, required this.onTap, this.size = 28, this.color});
  final String icon, label;
  final VoidCallback onTap;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    semanticLabel: label,
    radius: 24,
    child: SizedBox.square(
      dimension: 48,
      child: Center(
        child: AppIcon(icon, size: size, color: color),
      ),
    ),
  );
}

enum PillKind { primary, plain, glass, danger }

class PillButton extends StatelessWidget {
  const PillButton({super.key, required this.label, required this.onTap, this.kind = PillKind.primary, this.icon, this.big = false, this.gray = false});
  final String label;
  final VoidCallback? onTap;
  final PillKind kind;
  final String? icon;

  /// [gray] can be tapped, but something is missing first.
  final bool big, gray;

  @override
  Widget build(BuildContext context) {
    final color = gray
        ? muted
        : kind == PillKind.primary || kind == PillKind.danger
        ? Colors.white
        : (dark && kind == PillKind.plain ? navy : tealInk);
    final radius = big ? 30.0 : 17.0;
    return Opacity(
      opacity: onTap == null ? .45 : 1,
      child: Pressable(
        onTap: onTap,
        radius: radius,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          gradient: kind == PillKind.primary
              ? LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: dark ? const [Color(0xFF148270), Color(0xFF0A6153)] : const [Color(0xFF078577), Color(0xFF00695F)],
                )
              : null,
          color: switch (kind) {
            PillKind.primary => null,
            PillKind.danger => redFill,
            PillKind.plain => button,
            PillKind.glass => dark ? const Color(0x17FFFFFF) : const Color(0x59FFFFFF),
          },
          border: kind == PillKind.glass ? Border.all(color: dark ? const Color(0x38FFFFFF) : const Color(0xD9FFFFFF), width: 1.5) : null,
          boxShadow: kind == PillKind.glass ? null : glow(kind == PillKind.primary ? 0x3800766C : 0x264B9AA8, 18, 7),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: big ? 58 : 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[AppIcon(icon!, size: 23, color: color, stroke: 2), const SizedBox(width: 10)],
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: type(big ? 19 : 17.5, weight: 600, color: color),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The brightest spot of the emerald card.
const cardBright = Color(0xFF0D6A5B);

/// Clear glass. In the dark the [main] card of a page is emerald instead, the
/// one large thing in colour; use [onCard] for what it holds.
class GlassCard extends StatelessWidget {
  const GlassCard({super.key, required this.child, this.main = false, this.padding = const EdgeInsets.fromLTRB(22, 14, 22, 20)});
  final Widget child;
  final bool main;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _GlassShadow(dark ? (main ? const Color(0x400A6D5E) : const Color(0x00000000)) : const Color(0x213F9AA5)),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(cardRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 2.5, sigmaY: 2.5),
        child: Container(
          width: double.infinity,
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(cardRadius),
            border: Border.all(color: dark ? const Color(0x24FFFFFF) : const Color(0xB3FFFFFF)),
            gradient: dark && main
                ? const RadialGradient(center: Alignment.topRight, radius: 1.5, colors: [cardBright, Color(0xFF0A564A), Color(0xFF063A33)], stops: [0, .45, 1])
                : LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: dark
                        ? const [Color(0x24FFFFFF), Color(0x0FFFFFFF), Color(0x1AFFFFFF)]
                        : const [Color(0x99FFFFFF), Color(0x3DFFFFFF), Color(0x52FFFFFF)],
                    stops: const [0, .55, 1],
                  ),
          ),
          child: Grow(child: child),
        ),
      ),
    ),
  );
}

/// A large choice, for when there are only two or three.
class GlassTile extends StatelessWidget {
  const GlassTile({super.key, required this.icon, required this.label, required this.sub, required this.onTap});
  final String icon, label, sub;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    radius: cardRadius,
    decoration: BoxDecoration(
      gradient: glassTint,
      borderRadius: BorderRadius.circular(cardRadius),
      border: Border.all(color: edge, width: dark ? 1 : 2),
      boxShadow: glow(0x333F9AA5, 18, 8),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 20, 12, 18),
      child: Column(
        children: [
          Container(
            width: 58,
            height: 58,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
            child: AppIcon(icon, size: 29, color: Colors.white, stroke: 2),
          ),
          const SizedBox(height: 12),
          Text(label, textAlign: TextAlign.center, style: type(17.5, weight: 700)),
          const SizedBox(height: 2),
          Text(
            sub,
            textAlign: TextAlign.center,
            style: type(14, color: muted, height: 1.3),
          ),
        ],
      ),
    ),
  );
}

/// A drop of clear glass as the slider's knob.
class GlassKnob extends SliderComponentShape {
  const GlassKnob();
  static const _size = Size(34, 28);

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => _size;

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    // It swells a little while held.
    final box = Rect.fromCenter(center: center, width: _size.width + 6 * activationAnimation.value, height: _size.height + 3 * activationAnimation.value);
    final drop = RRect.fromRectAndRadius(box, const Radius.circular(18));
    context.canvas
      ..drawRRect(
        drop.shift(const Offset(0, 3)),
        Paint()
          ..color = const Color(0x5900766C)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      )
      ..drawRRect(drop, Paint()..shader = glassTint.createShader(box))
      ..drawRRect(
        drop.deflate(1),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = teal,
      );
  }
}

/// A shadow only outside the card, so the glass itself stays clear.
class _GlassShadow extends CustomPainter {
  const _GlassShadow(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final card = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(cardRadius));
    canvas
      ..save()
      ..clipPath(Path.combine(PathOperation.difference, Path()..addRect((Offset.zero & size).inflate(50)), Path()..addRRect(card)))
      ..drawRRect(
        card.shift(const Offset(0, 13)),
        Paint()
          ..color = color
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_GlassShadow old) => old.color != color;
}

/// The two translucent teal ribbons, drawn on a 393 by 380 area at top right.
class WavePainter extends CustomPainter {
  const WavePainter();

  static Path _outer() => Path()
    ..moveTo(150, 272)
    ..cubicTo(215, 264, 262, 240, 284, 212)
    ..cubicTo(312, 176, 312, 122, 393, 113);
  static Path _inner() => Path()
    ..moveTo(252, 290)
    ..cubicTo(272, 262, 282, 194, 350, 191)
    ..quadraticBezierTo(374, 191, 393, 209);

  @override
  void paint(Canvas canvas, Size size) {
    const area = Rect.fromLTWH(0, 0, 393, 380);
    canvas
      ..save()
      ..translate(size.width - 393, -56)
      ..saveLayer(area, Paint());
    void ribbon(Path edge, Path body, Alignment from, Alignment to, List<Color> colors, List<double> stops, double line) {
      final box = body.getBounds(), rim = edge.getBounds();
      canvas
        ..drawPath(body, Paint()..shader = LinearGradient(begin: from, end: to, colors: colors, stops: stops).createShader(box))
        ..drawPath(
          edge,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = line
            ..shader = const LinearGradient(colors: [Color(0x00FFFFFF), Colors.white], stops: [0, .5]).createShader(rim),
        );
    }

    ribbon(
      _outer(),
      _outer()
        ..lineTo(393, 330)
        ..cubicTo(330, 300, 240, 290, 150, 272),
      Alignment.topRight,
      const Alignment(-.7, 1),
      const [Color(0xE672DDD0), Color(0xCC9AE8DF), Color(0x00CDF2EE)],
      const [0, .45, 1],
      1,
    );
    ribbon(
      _inner(),
      _inner()
        ..lineTo(393, 350)
        ..cubicTo(350, 330, 300, 310, 252, 290),
      const Alignment(.5, -1),
      const Alignment(-.3, 1),
      const [Color(0xE64CC4B5), Color(0xB38BE0D5), Color(0x00D3F4F1)],
      const [0, .5, 1],
      .8,
    );
    canvas
      ..drawRect(
        area,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.black, Color(0x00000000)],
            stops: [.58, .84],
          ).createShader(area),
      )
      ..restore()
      ..restore();
  }

  @override
  bool shouldRepaint(WavePainter old) => false;
}

class Backdrop extends StatelessWidget {
  const Backdrop({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: dark
        ? const BoxDecoration(color: Colors.black)
        : const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFF1FBFD), Color(0xFFE5F6F7), Color(0xFFDAF1F3), Color(0xFFE8F6F8), Color(0xFFEBF7FA)],
              stops: [0, .24, .42, .58, 1],
            ),
          ),
    child: child,
  );
}

/// A screen: header, wave, content that scrolls, and an optional button that
/// sits at the bottom when there is room.
class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    required this.title,
    required this.children,
    this.onTitle,
    this.trailing,
    this.back = true,
    this.wave = true,
    this.bottom,
    this.bottomSpace = 28,
    this.most = 680,
    this.footer,
  });
  final String title;
  final VoidCallback? onTitle;
  final Widget? trailing, bottom;
  final bool back, wave;
  final List<Widget> children;
  final double bottomSpace;

  /// The widest its contents get.
  final double most;

  /// Rests at the foot of the page, even a short one.
  final Widget? footer;

  @override
  Widget build(BuildContext context) => Backdrop(
    child: SafeArea(
      bottom: false,
      child: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: CustomPaint(
              painter: wave && !dark ? const WavePainter() : null, // black stays black
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  sideSpace(box.maxWidth, most: most),
                  0,
                  sideSpace(box.maxWidth, most: most),
                  bottomSpace + MediaQuery.paddingOf(context).bottom,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        PageHeader(title: title, onTitle: onTitle, trailing: trailing, back: back),
                        ...children,
                      ],
                    ),
                    if (bottom != null) Padding(padding: const EdgeInsets.only(top: 26), child: bottom),
                    ?footer,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.title, this.onTitle, this.trailing, this.back = true});
  final String title;
  final VoidCallback? onTitle;
  final Widget? trailing;
  final bool back;

  @override
  Widget build(BuildContext context) {
    final text = Text(title, style: type(back ? (title.length > 16 ? 25 : 32) : 34, weight: 700, tight: -.03, height: 1.1));
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 72),
      child: Padding(
        padding: EdgeInsets.fromLTRB(back ? 0 : 6, 4, back ? 0 : 6, 10),
        child: Row(
          children: [
            if (back) ...[IconAction('back', label: 'Back', color: navy, onTap: () => Navigator.maybePop(context)), const SizedBox(width: 4)],
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: onTitle == null
                    ? Semantics(header: true, child: text)
                    : Pressable(
                        onTap: onTitle,
                        semanticLabel: '$title. Switch between money out and money in',
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(child: text),
                              const SizedBox(width: 8),
                              AppIcon('chev', size: 22, color: navy, stroke: 2.4),
                            ],
                          ),
                        ),
                      ),
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(6, 20, 4, 8),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Row(
        children: [
          Expanded(
            child: Semantics(header: true, child: Text(text, style: type(23, weight: 700, tight: -.02))),
          ),
          ?trailing,
        ],
      ),
    ),
  );
}

/// Solid, readable rows on white. [bleed] leaves out the card, for use in
/// [FadeToWhite]. The lines between rows start at [inset], after the icons.
class SolidList extends StatelessWidget {
  const SolidList({super.key, required this.children, this.bleed = false, this.inset = 0});
  final List<Widget> children;
  final double inset;
  final bool bleed;

  @override
  Widget build(BuildContext context) {
    final rows = Column(
      children: [
        for (final (i, c) in children.indexed) ...[if (i > 0) Divider(height: 1, thickness: 1, indent: inset, color: rowLine), c],
      ],
    );
    if (bleed) return Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: rows);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: paper,
        borderRadius: BorderRadius.circular(cardRadius),
        border: dark ? Border.all(color: const Color(0x14FFFFFF), strokeAlign: BorderSide.strokeAlignOutside) : null,
        boxShadow: glow(0x1F4B9AA8, 20, 8),
      ),
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 15), child: rows),
    );
  }
}

/// Lets the page turn white, edge to edge, over the height of a section title,
/// and return to mint after the last row.
class FadeToWhite extends StatelessWidget {
  const FadeToWhite({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => CustomPaint(painter: dark ? null : _Bleed(MediaQuery.sizeOf(context).width), child: child);
}

class _Bleed extends CustomPainter {
  const _Bleed(this.width);
  final double width;
  static const _above = 24.0, _title = 66.0, _below = 70.0;
  @override
  void paint(Canvas canvas, Size size) {
    final area = Rect.fromLTWH((size.width - width) / 2, -_above, width, _above + size.height + _below), clear = paper.withValues(alpha: 0);
    final gradient = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [clear, paper, paper, clear],
      stops: [0, (_above + _title) / area.height, 1 - _below / area.height, 1],
    );
    canvas.drawRect(area, Paint()..shader = gradient.createShader(area));
  }

  @override
  bool shouldRepaint(_Bleed old) => old.width != width;
}

class RowTile extends StatelessWidget {
  const RowTile({super.key, required this.title, this.leading, this.sub, this.amount, this.amountSub, this.end, this.onTap, this.label, this.dense = false});
  final Widget? leading, end;
  final bool dense;
  final String title;
  final String? sub, amount, amountSub, label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = ConstrainedBox(
      constraints: BoxConstraints(minHeight: dense ? 54 : 65),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: dense ? 4 : 8),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 18)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: 3, overflow: TextOverflow.ellipsis, style: type(17.5, weight: 600)),
                  if (sub?.isNotEmpty ?? false)
                    Text(
                      shown(context, sub!),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: type(14.5, color: muted, height: 1.35),
                    ),
                ],
              ),
            ),
            if (amount != null)
              Padding(
                padding: const EdgeInsets.only(left: 10),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .4),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(shown(context, amount!), style: type(17.5, weight: 600)),
                        if (amountSub != null) Text(amountSub!, style: type(14.5, color: muted, height: 1.35)),
                      ],
                    ),
                  ),
                ),
              ),
            ?end,
          ],
        ),
      ),
    );
    return onTap == null ? row : Pressable(onTap: onTap, semanticLabel: label, child: row);
  }
}

/// Goes by the name, so a person or a wish has the same colour everywhere.
Tint personTint(String name) => personTints[name.trim().toLowerCase().codeUnits.fold(0, (h, c) => (h * 17 + c) % 1000003) % personTints.length];

/// A soft circle with a little light through it.
class SoftCircle extends StatelessWidget {
  const SoftCircle({super.key, required this.tint, required this.child, this.size = 42});
  final Tint tint;
  final double size;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: dark ? const Color(0x24FFFFFF) : Colors.white),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color.lerp(tint.back, Colors.white, dark ? .12 : .45)!, tint.back],
      ),
      boxShadow: [BoxShadow(color: tint.color.withValues(alpha: .1), blurRadius: 6, offset: const Offset(0, 2))],
    ),
    child: child,
  );
}

class Avatar extends StatelessWidget {
  Avatar(this.name, {super.key, this.size = 42, this.picture, Tint? tint}) : tint = tint ?? personTint(name);
  final String name;
  final double size;
  final Tint tint;

  /// Shown instead of the first letter, once it has loaded.
  final ImageProvider? picture;

  @override
  Widget build(BuildContext context) {
    final p = picture;
    if (p == null) return ExcludeSemantics(child: _letter());
    return ExcludeSemantics(
      child: ClipOval(
        child: Image(
          image: p,
          width: size,
          height: size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          frameBuilder: (_, image, frame, _) => frame == null ? _letter() : image,
          errorBuilder: (_, _, _) => _letter(),
        ),
      ),
    );
  }

  Widget _letter() => SoftCircle(
    tint: tint,
    size: size,
    child: Text(
      name.isEmpty ? '?' : name.characters.first.toUpperCase(),
      textScaler: TextScaler.noScaling,
      style: type(size * .45, weight: 600, color: tint.color),
    ),
  );
}

/// One choice in a list of options.
class OptionRow extends StatelessWidget {
  const OptionRow({super.key, required this.label, required this.selected, required this.onTap, this.icon, this.leading, this.sub, this.onlyOne = true});
  final String label;
  final Widget? leading;

  /// False when several rows can be chosen together.
  final bool onlyOne;
  final String? icon, sub;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    inMutuallyExclusiveGroup: onlyOne,
    checked: selected,
    child: RowTile(
      title: label,
      sub: sub,
      leading: leading ?? (icon == null ? null : AppIcon(icon!)),
      onTap: onTap,
      end: Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: selected ? fill : null,
          border: Border.all(color: selected ? fill : (dark ? muted : const Color(0xFF7E8E9B)), width: 1.6),
        ),
        child: selected ? const Center(child: AppIcon('check', size: 16, color: Colors.white, stroke: 2.6)) : null,
      ),
    ),
  );
}

/// A red message, announced as soon as it appears.
class FieldWarning extends StatelessWidget {
  const FieldWarning(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: redPaper,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: red, width: 1.5),
      ),
      child: Text(text, style: type(15, weight: 600, color: red)),
    ),
  );
}

class LabeledField extends StatelessWidget {
  const LabeledField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.keyboard,
    this.maxLength = 60,
    this.formatters,
    this.warning,
    this.onChanged,
    this.autofocus = false,
    this.outlined = true,
    this.lines = 1,
  });
  final String label;
  final String? hint, warning;
  final TextEditingController controller;
  final TextInputType? keyboard;
  final int maxLength;
  final List<TextInputFormatter>? formatters;
  final ValueChanged<String>? onChanged;
  final bool autofocus;

  /// Needed on white panels; the Add expense screen has none in the design.
  final bool outlined;
  final int lines;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(label, style: type(16, color: muted)),
          ),
        ),
        Semantics(
          label: label,
          child: TextField(
            controller: controller,
            autofocus: autofocus,
            keyboardType: keyboard,
            minLines: 1,
            maxLines: lines,
            onChanged: onChanged,
            textCapitalization: keyboard == null ? TextCapitalization.sentences : TextCapitalization.none,
            inputFormatters: [...?formatters, LengthLimitingTextInputFormatter(maxLength)],
            style: type(17),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: type(17, color: hintInk),
              filled: true,
              fillColor: paper,
              contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: outlined ? BorderSide(color: fieldEdge) : BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: teal, width: 2),
              ),
            ),
          ),
        ),
        if (warning != null) FieldWarning(warning!),
      ],
    ),
  );
}

/// A panel from the bottom of the screen. Swiping it away means Cancel.
Future<T?> showSheet<T>(
  BuildContext context, {
  required String title,
  String? text,
  required List<Widget> Function(BuildContext context, StateSetter setState) children,
}) {
  // Otherwise the keyboard returns when the panel closes and covers the form.
  FocusManager.instance.primaryFocus?.unfocus();
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    constraints: const BoxConstraints(maxWidth: 560),
    useSafeArea: true,
    barrierColor: veil,
    sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : const AnimationStyle(duration: Duration(milliseconds: 380), reverseDuration: Duration(milliseconds: 220)),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 10, 20, 24 + MediaQuery.viewInsetsOf(context).bottom + MediaQuery.paddingOf(context).bottom),
        child: _Rise(
          children: [
            Center(
              child: Container(
                width: 38,
                height: 5,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(color: dark ? const Color(0xFF4A504E) : const Color(0xFFBFDAD9), borderRadius: BorderRadius.circular(3)),
              ),
            ),
            Semantics(header: true, child: Text(title, style: type(23, weight: 700, tight: -.02))),
            if (text != null)
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 10),
                child: Text(text, style: type(16, color: muted, height: 1.4)),
              ),
            ...children(context, setState),
          ],
        ),
      ),
    ),
  );
}

/// A panel's contents, which float up just behind the panel itself.
class _Rise extends StatelessWidget {
  const _Rise({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween(begin: 0.0, end: 1.0),
    duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 480),
    curve: Curves.easeOutCubic,
    builder: (_, t, child) => Transform.translate(
      offset: Offset(0, 26 * (1 - t)),
      child: Opacity(opacity: t, child: child),
    ),
    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
  );
}

/// A question with one action and a way out. True only when confirmed.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  String? text,
  required String yes,
  String no = 'Cancel',
  List<Widget> extra = const [],
  bool danger = false,
}) async =>
    await showSheet<bool>(
      context,
      title: title,
      text: text,
      children: (context, _) => [
        ...extra,
        const SizedBox(height: 10),
        PillButton(label: yes, kind: danger ? PillKind.danger : PillKind.primary, onTap: () => Navigator.pop(context, true)),
        const SizedBox(height: 10),
        PillButton(label: no, kind: PillKind.plain, onTap: () => Navigator.pop(context, false)),
      ],
    ) ??
    false;

/// Says something for a moment. With [undo] it can also be taken back, just
/// above the dock, or [high] enough for a button there.
void toast(BuildContext context, String text, {VoidCallback? undo, bool high = false}) =>
    showToast(ScaffoldMessenger.of(context), text, undo: undo, high: high);

void showToast(ScaffoldMessengerState messenger, String text, {VoidCallback? undo, bool high = false, bool low = false}) {
  final wide = isWide(messenger.context), down = low || undo != null && !high;
  // Longer to read, longer on screen, and time enough to change one's mind.
  final time = Duration(milliseconds: 2400 + 50 * (text.length - 20).clamp(0, 100) + (undo == null ? 0 : 3600));
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        padding: EdgeInsets.zero,
        content: ToastCard(
          text,
          onUndo: undo == null
              ? null
              : () {
                  undo();
                  HapticFeedback.lightImpact();
                  showToast(messenger, 'Undone', low: !high, high: high);
                },
        ),
        behavior: SnackBarBehavior.floating,
        dismissDirection: DismissDirection.horizontal,
        backgroundColor: dark ? const Color(0xFF2E3432) : navy,
        width: wide ? 420 : null,
        margin: wide ? null : EdgeInsets.fromLTRB(undo == null ? 40 : 16, 0, undo == null ? 40 : 16, down ? 104 : (high ? 206 : 184)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        duration: undo != null && MediaQuery.accessibleNavigationOf(messenger.context) ? const Duration(seconds: 20) : time,
      ),
    );
}

class ToastCard extends StatelessWidget {
  const ToastCard(this.text, {super.key, this.onUndo});
  final String text;
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    final said = Text(
      text,
      textAlign: onUndo == null ? TextAlign.center : TextAlign.start,
      style: type(15, color: Colors.white),
    );
    if (onUndo == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Center(heightFactor: 1, child: said),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 6, 6),
      child: Row(
        children: [
          Expanded(child: said),
          const SizedBox(width: 12),
          // Apart from the message, for a screen reader.
          Semantics(
            container: true,
            child: Pressable(
              onTap: onUndo,
              radius: 19,
              // A drop of glass on the dark bar.
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(19),
                border: Border.all(color: const Color(0x33FFFFFF)),
                gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0x38FFFFFF), Color(0x14FFFFFF)]),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const AppIcon('undo', size: 19, color: Color(0xFF8FE9D6), stroke: 2.2),
                      const SizedBox(width: 8),
                      Text('Undo', style: type(15.5, weight: 700, color: const Color(0xFF8FE9D6))),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The tabs at the side of a wide window, with the + button above them.
class SideBar extends StatelessWidget {
  const SideBar({super.key, required this.index, required this.onTab, required this.onAdd, this.onAndroid});
  final int index;
  final ValueChanged<int> onTab;
  final VoidCallback onAdd;

  /// Offers the phone app, on the website.
  final VoidCallback? onAndroid;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 232,
    child: SafeArea(
      child: SingleChildScrollView(
        clipBehavior: Clip.none,
        padding: const EdgeInsets.fromLTRB(20, 22, 4, 20),
        child: GlassCard(
          padding: const EdgeInsets.fromLTRB(12, 18, 12, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const SizedBox(width: 6),
                  ClipRRect(borderRadius: BorderRadius.circular(9), child: Image.asset('assets/logo.png', width: 34, height: 34, excludeFromSemantics: true)),
                  const SizedBox(width: 11),
                  Flexible(
                    child: FittedBox(child: Text('Rupolog', style: type(21, weight: 700, tight: -.02))),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              PillButton(label: 'Add', icon: 'plus', onTap: onAdd),
              const SizedBox(height: 16),
              for (final (i, (icon, label)) in Dock.tabs.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: MergeSemantics(
                    child: Semantics(
                      selected: i == index,
                      child: Pressable(
                        onTap: () => onTab(i),
                        radius: 24,
                        decoration: i == index
                            ? BoxDecoration(
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(color: dark ? const Color(0x24FFFFFF) : const Color(0x80FFFFFF)),
                                gradient: mintGlass,
                              )
                            : const BoxDecoration(),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            child: Row(
                              children: [
                                AppIcon(icon, size: 24, stroke: 1.7, color: i == index ? tealInk : dockInk),
                                const SizedBox(width: 13),
                                Flexible(
                                  child: Text(
                                    label,
                                    style: type(16, weight: i == index ? 600 : 500, color: i == index ? tealInk : dockInk),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              if (onAndroid != null) ...[
                Padding(
                  padding: EdgeInsets.fromLTRB(8, 10, 8, 12),
                  child: Divider(height: 1, thickness: 1, color: dark ? hairline : const Color(0x667FA3AC)),
                ),
                Pressable(
                  onTap: onAndroid,
                  radius: 18,
                  decoration: BoxDecoration(
                    gradient: glassTint,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: edge, width: dark ? 1 : 1.5),
                    boxShadow: glow(0x263F9AA5, 12, 5),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    child: Row(
                      children: [
                        const AppIcon('phone', size: 24, stroke: 1.7),
                        const SizedBox(width: 11),
                        Flexible(
                          child: Text('Get the Android app', style: type(14.5, weight: 600, color: tealInk, height: 1.25)),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

/// The floating glass dock with its separate + button.
class Dock extends StatelessWidget {
  const Dock({super.key, required this.index, required this.onTab, required this.onAdd, this.pages});
  final int index;

  /// The pages being swiped, which the glass highlight follows.
  final PageController? pages;
  final ValueChanged<int> onTab;
  final VoidCallback onAdd;
  static const tabs = [('home', 'Home'), ('hist', 'Activity'), ('users', 'People'), ('heart', 'Wishlist')];

  /// Moves the pages with a finger sliding along the dock.
  void _drag(double by) {
    final p = pages;
    if (p == null || !p.hasClients) return;
    p.jumpTo((p.position.pixels + by * p.position.viewportDimension).clamp(0, p.position.maxScrollExtent));
  }

  /// Comes to rest on the nearest page, or the next one after a flick.
  void _settle(double speed, bool still) {
    final p = pages;
    if (p == null || !p.hasClients) return;
    final to = (p.page! + speed.clamp(-4, 4) * .12).round().clamp(0, tabs.length - 1);
    still ? p.jumpToPage(to) : p.animateToPage(to, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Row(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) => GestureDetector(
              excludeFromSemantics: true,
              onHorizontalDragUpdate: (d) => _drag(d.delta.dx / box.maxWidth * tabs.length),
              onHorizontalDragEnd: (d) => _settle(d.velocity.pixelsPerSecond.dx / box.maxWidth * tabs.length, still),
              onHorizontalDragCancel: () => _settle(0, still),
              child: DecoratedBox(
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(36), boxShadow: glow(0x2E3F9AA5, 24, 10)),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(36),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
                    child: Container(
                      height: 70,
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: dark ? const Color(0xC7202423) : const Color(0xA8EDF9FA),
                        borderRadius: BorderRadius.circular(36),
                        border: Border.all(color: dark ? const Color(0x24FFFFFF) : const Color(0x80FFFFFF)),
                      ),
                      child: Stack(
                        children: [
                          ListenableBuilder(
                            listenable: pages ?? const AlwaysStoppedAnimation(0),
                            builder: (context, glass) {
                              final p = pages, moving = p != null && p.hasClients && p.position.haveDimensions;
                              final at = moving ? p.page!.clamp(0, tabs.length - 1).toDouble() : index.toDouble();
                              // Between two tabs it stretches, like a drop of water.
                              final stretch = still ? 0 : .22 * math.sin(math.pi * (at - at.floor()));
                              return Align(
                                alignment: Alignment(-1 + at * 2 / (tabs.length - 1), 0),
                                child: FractionallySizedBox(widthFactor: (1 + stretch) / tabs.length, heightFactor: 1 - stretch * .35, child: glass),
                              );
                            },
                            child: DecoratedBox(
                              key: const ValueKey('dock glass'),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(30),
                                border: Border.all(color: dark ? const Color(0x24FFFFFF) : const Color(0x80FFFFFF)),
                                gradient: mintGlass,
                              ),
                            ),
                          ),
                          Row(
                            children: [
                              for (final (i, (icon, label)) in tabs.indexed)
                                Expanded(
                                  child: MergeSemantics(
                                    child: Semantics(
                                      selected: i == index,
                                      child: Pressable(
                                        onTap: () => onTab(i),
                                        radius: 30,
                                        child: Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            AppIcon(icon, size: 26, stroke: 1.7, color: i == index ? tealInk : dockInk),
                                            const SizedBox(height: 3),
                                            Padding(
                                              padding: const EdgeInsets.symmetric(horizontal: 2),
                                              child: FittedBox(
                                                fit: BoxFit.scaleDown,
                                                child: Text(
                                                  label,
                                                  maxLines: 1,
                                                  textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
                                                  style: type(13, weight: i == index ? 600 : 500, color: i == index ? tealInk : dockInk),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 9),
        Pressable(
          onTap: onAdd,
          semanticLabel: 'Add transaction',
          radius: 30,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const RadialGradient(
              center: Alignment(-.3, -.5),
              radius: .9,
              colors: [Color(0xFF19A08F), Color(0xFF00766C), Color(0xFF005A52)],
              stops: [0, .5, 1],
            ),
            border: Border.all(color: dark ? const Color(0x38FFFFFF) : const Color(0xFFD3F4F0), width: dark ? 1.5 : 2.5),
            boxShadow: glow(0x4D00766C, 20, 8),
          ),
          child: const SizedBox.square(
            dimension: 60,
            child: Center(child: AppIcon('plus', size: 27, color: Colors.white)),
          ),
        ),
      ],
    );
  }
}

/// A setting that is on or off.
class SwitchRow extends StatelessWidget {
  const SwitchRow({super.key, required this.label, required this.on, required this.onTap, this.sub, this.icon});
  final String label;
  final String? sub, icon;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    toggled: on,
    child: RowTile(
      title: label,
      sub: sub,
      leading: icon == null ? null : AppIcon(icon!),
      onTap: onTap,
      end: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 150),
        width: 50,
        height: 30,
        margin: const EdgeInsets.only(left: 10),
        padding: const EdgeInsets.all(3),
        alignment: on ? Alignment.centerRight : Alignment.centerLeft,
        decoration: BoxDecoration(color: on ? fill : (dark ? const Color(0xFF6A7270) : const Color(0xFF7A8A97)), borderRadius: BorderRadius.circular(16)),
        child: const DecoratedBox(
          decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle),
          child: SizedBox.square(dimension: 24),
        ),
      ),
    ),
  );
}
