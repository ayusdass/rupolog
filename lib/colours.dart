import 'package:flutter/widgets.dart';

/// How the app is drawn on this device.
enum Appearance { light, dark, same }

/// What the user chose. The app draws itself again when it changes.
final appearance = ValueNotifier(Appearance.light);

bool get dark => switch (appearance.value) {
  Appearance.light => false,
  Appearance.dark => true,
  Appearance.same => WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark,
};

// Every colour is read anew on each build, so none of these may go into a
// const widget or a field.
Color _c(int light, int darkOne) => Color(dark ? darkOne : light);

/// Text, from the strongest to the quietest.
Color get navy => _c(0xFF10233D, 0xFFFFFFFF);
Color get inkSoft => _c(0xFF2C4053, 0xFFDDE5E3);
Color get dockInk => _c(0xFF33475A, 0xFFDDE5E3);
Color get muted => _c(0xFF4B5D70, 0xFFA3A9A7);
Color get hintInk => _c(0xFF5F7283, 0xFFA3A9A7);

/// Icons and words that can be tapped, and [fill] behind white ones.
Color get teal => _c(0xFF00766C, 0xFF6FDCC4);
Color get tealInk => _c(0xFF00695F, 0xFF6FDCC4);
Color get fill => _c(0xFF00766C, 0xFF12806F);

/// Warnings and errors only, and [redFill] behind white words.
Color get red => _c(0xFFB3261E, 0xFFFFA59C);
const redFill = Color(0xFFB3261E);
Color get redPaper => _c(0xFFFFF5F4, 0xFF2B1614);

/// Pages, cards, panels and the lines on them.
Color get mist => _c(0xFFF4F7FA, 0xFF1F2221);
Color get paper => _c(0xFFFBFDFE, 0xFF151716);
Color get sheetPaper => _c(0xFFF6FBFC, 0xFF1A1D1C);
Color get button => _c(0xFFFBFDFE, 0xFF2A2F2D);
Color get hairline => _c(0xFFD3E0E6, 0xFF353A38);
Color get rowLine => _c(0xFFE9F0F3, 0xFF2A2E2C);
Color get fieldEdge => _c(0xFFB9CCD4, 0xFF6E7573);
Color get edge => _c(0xFFFBFDFE, 0x26FFFFFF);
Color get veil => _c(0x5910233D, 0xA6000000);

/// On the one emerald card of a page, where quiet or teal words would be lost.
Color onCard(Color light) => dark ? const Color(0xFFE2EFEC) : light;
Color get hintOnCard => _c(0xFF5F7283, 0xFFBFD8D1);
Color get redOnCard => _c(0xFFB3261E, 0xFFFFD3CE);

/// A shadow is hardly seen on black.
List<BoxShadow> glow(int light, double blur, double down) => [
  BoxShadow(color: dark ? const Color(0x66000000) : Color(light), blurRadius: blur, offset: Offset(0, down)),
];

LinearGradient _slant(List<int> light, List<int> darkOnes) =>
    LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [for (final c in dark ? darkOnes : light) Color(c)]);

/// The light through a piece of tinted glass.
LinearGradient get glassTint => _slant([0xFFF7FDFC, 0xFFCDEFEA, 0xFFE9F8F6], [0xFF323735, 0xFF212524, 0xFF2A2F2D]);
LinearGradient get mintGlass => _slant([0xFFD9F5EE, 0xFFC3ECE2], [0x336FDCC4, 0x206FDCC4]);

/// Soft backgrounds and the ink that reads well on each.
typedef Tint = ({Color color, Color back});
Tint _t(int ink, int back, int darkInk, int darkBack) => (color: _c(ink, darkInk), back: _c(back, darkBack));

Tint get blueTint => _t(0xFF1F5F9E, 0xFFDDEBFA, 0xFFA9CDF6, 0xFF1E3047);
Tint get mintTint => _t(0xFF005F57, 0xFFC9EFE8, 0xFF8FDDCE, 0xFF17382F);
List<Tint> get personTints => [
  blueTint,
  _t(0xFF8A4900, 0xFFFFE8C9, 0xFFF3C78C, 0xFF3D2C17),
  _t(0xFF9E3A26, 0xFFFDE0DA, 0xFFF5B3A3, 0xFF42251E),
  mintTint,
  _t(0xFF32682A, 0xFFDFF1D3, 0xFFB5DDA5, 0xFF24371F),
  _t(0xFF5B3F9E, 0xFFE8E1FA, 0xFFCDBBF5, 0xFF2F2648),
  _t(0xFF943166, 0xFFFADFEC, 0xFFF2AECB, 0xFF40222F),
];
Tint get lentTint => _t(0xFF9A5200, 0xFFFFEBD0, 0xFFF3C78C, 0xFF3D2C17);
Tint get repaidTint => _t(0xFFB2452F, 0xFFFDE0DA, 0xFFF5B3A3, 0xFF42251E);
Tint get borrowedTint => _t(0xFF00766C, 0xFFD2F3EC, 0xFF8FDDCE, 0xFF17382F);
Tint get gotBackTint => _t(0xFF39752B, 0xFFDFF1D3, 0xFFB5DDA5, 0xFF24371F);
