import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'ledger.dart';
import 'look.dart';
import 'money.dart';
import 'page.dart' if (dart.library.js_interop) 'page_web.dart';
import 'store.dart';

/// One month, ready to read or print. Amounts are always the real ones.
class Report {
  Report(AppData data, this.month, {required this.today})
    : budget = data.budget,
      spent = spentIn(data.txs, month),
      groups = byCategory(data.txs, month),
      expenses = [
        for (final t in newestFirst(data.txs).reversed)
          if (t.date.startsWith(month) && t.type == TxType.personal) t,
      ],
      loans = [
        for (final t in newestFirst(data.txs).reversed)
          if (t.date.startsWith(month) && t.type != TxType.personal) (t, data.person(t.personId)?.name ?? ''),
      ];
  final String month, today;
  final int budget, spent;
  final List<({String category, int paise})> groups;

  /// The oldest first, like a bank statement.
  final List<Tx> expenses;
  final List<(Tx, String)> loans;

  bool get isEmpty => expenses.isEmpty && loans.isEmpty;

  /// January 2027
  String get name => '${monthNames[int.parse(month.substring(5)) - 1]} ${month.substring(0, 4)}';
  String get file => 'Rupolog-${name.replaceAll(' ', '-')}';

  String? get left => budget == 0
      ? null
      : spent > budget
      ? '${rupees(spent - budget)} over'
      : '${rupees(budget - spent)} left';
}

// An A4 page, in points.
const _wide = 595.0, _high = 842.0, _edge = 44.0, _bottom = _high - 56;
const _sharp = 200 / 72;
const _ink = Color(0xFF14233B), _soft = Color(0xFF5A6B7B), _line = Color(0xFFDDE7E6), _emerald = Color(0xFF00766C);

/// The report as a PDF. Each page is drawn by the app itself and kept as a
/// picture, so a name in any script comes out as it does on the screen.
///
/// shortcut: its text cannot be selected; the spreadsheet is for that.
Future<Uint8List> reportPdf(Report r) async {
  final logo = await _logo(), pages = _layOut(r, logo), pictures = <({Uint8List bytes, int width, int height})>[];
  for (var i = 0; i < pages.length; i++) {
    final recorder = ui.PictureRecorder(), canvas = Canvas(recorder)..scale(_sharp);
    canvas.drawRect(const Rect.fromLTWH(0, 0, _wide, _high), Paint()..color = const Color(0xFFFFFFFF));
    for (final draw in pages[i]) {
      draw(canvas);
    }
    _text(canvas, 'Made with Rupolog on ${dayLabel(r.today, today: '0000')}', _edge, _high - 36, size: 9, color: _soft);
    _text(canvas, 'Page ${i + 1} of ${pages.length}', _wide - _edge, _high - 36, size: 9, color: _soft, right: true);
    final picture = recorder.endRecording(), width = (_wide * _sharp).round(), height = (_high * _sharp).round();
    final image = await picture.toImage(width, height);
    final rgba = (await image.toByteData())!.buffer.asUint8List(), rgb = Uint8List(width * height * 3);
    for (var from = 0, to = 0; from < rgba.length; from += 4) {
      rgb[to++] = rgba[from];
      rgb[to++] = rgba[from + 1];
      rgb[to++] = rgba[from + 2];
    }
    picture.dispose();
    image.dispose();
    pictures.add((bytes: await squeeze(rgb), width: width, height: height));
  }
  logo.dispose();
  return pdfOf(pictures, title: 'Rupolog, ${r.name}');
}

Future<ui.Image> _logo() async {
  final file = await rootBundle.load('assets/logo.png');
  final codec = await ui.instantiateImageCodec(file.buffer.asUint8List(file.offsetInBytes, file.lengthInBytes), targetWidth: 160);
  final image = (await codec.getNextFrame()).image;
  codec.dispose();
  return image;
}

typedef _Draw = void Function(Canvas);

List<List<_Draw>> _layOut(Report r, ui.Image logo) {
  final pages = <List<_Draw>>[[]];
  var y = 0.0;

  /// Puts something [high] on this page, or the next one if [room] is lacking.
  void put(double high, void Function(Canvas c, double y) draw, {double? room}) {
    if (y + (room ?? high) > _bottom) {
      pages.add([]);
      y = _edge;
    }
    final at = y;
    pages.last.add((c) => draw(c, at));
    y += high;
  }

  // A heading stays with the first rows under it.
  void heading(String text) => put(40, (c, y) => _text(c, text, _edge, y + 16, size: 14, weight: 700), room: 100);

  void row(String day, String what, String kind, String amount, {bool good = false}) => put(24, (c, y) {
    _text(c, day, _edge, y + 6, size: 10.5, color: _soft);
    _text(c, what, _edge + 62, y + 6, size: 10.5, weight: 600, most: 230);
    _text(c, kind, _edge + 304, y + 6, size: 10.5, color: _soft, most: 100);
    _text(c, amount, _wide - _edge, y + 6, size: 10.5, weight: 600, right: true, color: good ? _emerald : _ink);
    c.drawLine(Offset(_edge, y + 24), Offset(_wide - _edge, y + 24), Paint()..color = _line);
  });

  put(112, (c, _) {
    const band = Rect.fromLTWH(0, 0, _wide, 96);
    c.drawRect(band, Paint()..shader = const LinearGradient(colors: [Color(0xFF148270), Color(0xFF084C42)]).createShader(band));
    const spot = Rect.fromLTWH(_edge, 24, 48, 48);
    c
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(spot, const Radius.circular(13)));
    paintImage(canvas: c, rect: spot, image: logo, fit: BoxFit.cover, filterQuality: FilterQuality.high);
    c.restore();
    _text(c, r.name, _edge + 62, 24, size: 22, weight: 700, color: const Color(0xFFFFFFFF));
    _text(c, 'Monthly report', _edge + 62, 53, size: 11.5, color: const Color(0xFFD5EFE9));
  });

  put(66, (c, y) {
    final facts = [
      ('Total spent', rupees(r.spent)),
      if (r.left case final left?) ...[('Budget', rupees(r.budget)), ('Of your budget', left)],
    ];
    for (final (i, (label, value)) in facts.indexed) {
      final box = RRect.fromRectAndRadius(Rect.fromLTWH(_edge + i * 172.0, y + 4, 163, 56), const Radius.circular(12));
      c.drawRRect(box, Paint()..color = const Color(0xFFEAF7F4));
      _text(c, label, box.left + 13, y + 13, size: 9.5, color: _soft);
      _text(c, value, box.left + 13, y + 29, size: 16, weight: 700, most: 138);
    }
  });

  if (r.groups.isNotEmpty) {
    heading('By category');
    for (final g in r.groups) {
      put(25, (c, y) {
        final percent = (g.paise * 100 / r.spent).round();
        _text(c, g.category, _edge, y + 6, size: 10.5, weight: 600, most: 120);
        final bar = Rect.fromLTWH(_edge + 130, y + 9, 220 * g.paise / r.groups.first.paise, 8);
        c.drawRRect(RRect.fromRectAndRadius(bar, const Radius.circular(4)), Paint()..color = _emerald);
        _text(c, percent == 0 ? '<1%' : '$percent%', _edge + 394, y + 6, size: 10.5, color: _soft, right: true);
        _text(c, rupees(g.paise), _wide - _edge, y + 6, size: 10.5, weight: 600, right: true);
      });
    }
  }
  String day(Tx t) => dayLabel(t.date, today: r.month);
  if (r.expenses.isNotEmpty) {
    heading('Expenses');
    for (final t in r.expenses) {
      row(day(t), [t.merchant, t.note, 'Expense'].firstWhere((s) => s.isNotEmpty), t.category.isEmpty ? 'Other' : t.category, rupees(t.paise));
    }
  }
  if (r.loans.isNotEmpty) {
    heading('Loans and repayments');
    for (final (t, who) in r.loans) {
      row(day(t), t.note.isEmpty ? who : '$who, ${t.note}', t.type.label, '${t.type.incoming ? '+' : '−'}${rupees(t.paise)}', good: t.type.incoming);
    }
  }
  return pages;
}

void _text(Canvas c, String text, double x, double y, {required double size, int weight = 400, Color color = _ink, double most = 400, bool right = false}) {
  final p = TextPainter(
    text: TextSpan(
      text: text.replaceAll(RegExp(r'\s+'), ' '),
      style: type(size, weight: weight, color: color),
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
    ellipsis: '…',
  )..layout(maxWidth: most);
  p.paint(c, Offset(right ? x - p.width : x, y));
  p.dispose();
}

/// A PDF with one picture on each page, in red, green and blue, squeezed.
Uint8List pdfOf(List<({Uint8List bytes, int width, int height})> pages, {required String title}) {
  final out = BytesBuilder(), starts = <int>[];
  void say(String s) => out.add(latin1.encode(s));
  void thing(String s, [Uint8List? stream]) {
    starts.add(out.length);
    say('${starts.length} 0 obj\n$s\n');
    if (stream != null) {
      say('stream\n');
      out.add(stream);
      say('\nendstream\n');
    }
    say('endobj\n');
  }

  say('%PDF-1.4\n%\xE2\xE3\xCF\xD3\n');
  thing('<</Type/Catalog/Pages 2 0 R>>');
  thing('<</Type/Pages/Count ${pages.length}/Kids[${[for (var i = 0; i < pages.length; i++) '${4 + i * 3} 0 R'].join(' ')}]>>');
  thing('<</Title($title)/Producer(Rupolog)>>');
  for (final p in pages) {
    final n = starts.length + 1, draw = latin1.encode('q $_wide 0 0 $_high 0 0 cm /I Do Q');
    thing('<</Type/Page/Parent 2 0 R/MediaBox[0 0 $_wide $_high]/Resources<</XObject<</I ${n + 2} 0 R>>>>/Contents ${n + 1} 0 R>>');
    thing('<</Length ${draw.length}>>', draw);
    thing(
      '<</Type/XObject/Subtype/Image/Width ${p.width}/Height ${p.height}/ColorSpace/DeviceRGB/BitsPerComponent 8'
      '/Filter/FlateDecode/Length ${p.bytes.length}>>',
      p.bytes,
    );
  }
  final table = out.length;
  say('xref\n0 ${starts.length + 1}\n0000000000 65535 f \n');
  for (final s in starts) {
    say('${'$s'.padLeft(10, '0')} 00000 n \n');
  }
  say('trailer\n<</Size ${starts.length + 1}/Root 1 0 R/Info 3 0 R>>\nstartxref\n$table\n%%EOF\n');
  return out.takeBytes();
}
