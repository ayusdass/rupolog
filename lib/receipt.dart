import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'ledger.dart';
import 'money.dart';

/// One line of a receipt and where it was. [shapes] is how many separate
/// shapes are drawn where the amount is, when that could be counted.
class ReceiptLine {
  const ReceiptLine(this.text, {required this.left, required this.top, required this.right, required this.bottom, this.shapes});
  final String text;
  final double left, top, right, bottom;
  final int? shapes;
}

enum ReceiptStatus { paid, failed, pending, setUp }

/// What a receipt seems to say. Blank or null where it does not say.
class Receipt {
  const Receipt({
    this.status = ReceiptStatus.paid,
    this.incoming = false,
    this.party = '',
    this.reference = '',
    this.paise,
    this.otherPaise,
    this.sure = false,
    this.date,
  });
  final ReceiptStatus status;
  final bool incoming;
  final String party, reference;

  /// The likeliest amount, and another it could be. Unless [sure], the user
  /// has to confirm it.
  final int? paise, otherPaise;
  final bool sure;
  final String? date;
}

RegExp _re(String pattern) => RegExp(pattern, caseSensitive: false, unicode: true);

/// Shared text as lines. Links are dropped: they are never opened.
List<ReceiptLine> linesOf(String text) => [
  for (final (i, l) in text.replaceAll(RegExp(r'\S+://\S+'), '').split('\n').indexed)
    if (l.trim().isNotEmpty) ReceiptLine(l.trim(), left: 0, top: i * 2, right: 1, bottom: i * 2 + 1),
];

final _notes = _re(r'^(?:notes?|message|remarks?)\b');
final _failed = _re(r'\b(?:fail(?:ed|ure)?|declined|unsuccessful|cancell?ed|rejected|reversed|not (?:completed|processed|successful))\b');
final _pending = _re(r'\b(?:pending|processing(?! fee)|in progress|awaiting|waiting)\b');
final _setUp = _re(r'\bset ?up success|\bmandate (?:created|registered|approved|set ?up)|\bautopay (?:created|registered|set ?up)|\bwill be automatically');
final _out = _re(r'\b(?:debited|deducted)\b|\b(?:paid|sent) to\b|\byou paid\b|\bpaid successfully\b');
final _in = _re(r'\b(?:received|credited)\b');
final _side = RegExp(r'^(from|to)\b', caseSensitive: false, multiLine: true);
final _moved = _re(r'\b(?:paid|sent|debited|credited|received|transferred)\b');

Receipt readReceipt(List<ReceiptLine> lines, {required String today}) {
  final ordered = _readingOrder(lines), texts = [for (final l in ordered) l.text], text = texts.join('\n');
  final said = texts.where((t) => !_notes.hasMatch(t)).join('\n');
  // Without any of these words, the first of From and To tells.
  final incoming = !_out.hasMatch(said) && (_in.hasMatch(said) || (!_moved.hasMatch(said) && _side.firstMatch(said)?[1]?.toLowerCase() == 'from'));
  final (paise, otherPaise, sure) = _amount(ordered, text);
  return Receipt(
    status: _failed.hasMatch(said)
        ? ReceiptStatus.failed
        : _pending.hasMatch(said)
        ? ReceiptStatus.pending
        : _setUp.hasMatch(said)
        ? ReceiptStatus.setUp
        : ReceiptStatus.paid,
    incoming: incoming,
    party: _party(texts, incoming),
    reference: _reference(text),
    paise: paise,
    otherPaise: otherPaise,
    sure: sure,
    date: _date(text, today),
  );
}

/// Top to bottom, and left to right within a row.
List<ReceiptLine> _readingOrder(List<ReceiptLine> lines) {
  double middle(ReceiptLine l) => (l.top + l.bottom) / 2;
  final rows = <List<ReceiptLine>>[];
  for (final l in [...lines]..sort((a, b) => middle(a).compareTo(middle(b)))) {
    final row = rows.lastOrNull?.first;
    if (row != null && middle(l) - middle(row) < (row.bottom - row.top) / 2) {
      rows.last.add(l);
    } else {
      rows.add([l]);
    }
  }
  return [for (final r in rows) ...r..sort((a, b) => a.left.compareTo(b.left))];
}

// ---------- amount ----------

const _number = r'\d[\d,]*(?:\.\d{1,2})?(?!\d)';
final _marked = _re('(?:₹|\\brs\\.?|\\binr)\\s*($_number)');
final _notPaid = _re(r'\b(?:bal|balance|cashback|rewards?|won|earned|limit|fee|charges?|discount|saved)\b\W*(?:\w+\W+)?$');

/// An amount on its own. The reader does not know ₹, so it may be missing, a
/// letter or bracket, or a digit in front of the others.
final _alone = _re(r'^(?:(?:you )?(?:paid|sent|received)|amount|total)?[\s:]*([₹%{(\[RFTZ?])?\s?(\d[\d,]*(?:\.\d{1,3})?)$');

bool mayBeAmount(String line) => _alone.hasMatch(line);

typedef _Reading = (int? paise, int? other, bool sure);

_Reading _amount(List<ReceiptLine> lines, String text) {
  final digits = _digits(lines), spelled = _re(r'\brupees\b([^\d]{1,150}?)\bonly\b').firstMatch(text)?[1];
  final words = spelled == null ? null : wordsToPaise(spelled);
  if (words == null) return digits;
  final (paise, other, _) = digits;
  return paise == null || words == paise || words == other ? (words, null, true) : (words, paise, false);
}

_Reading _digits(List<ReceiptLine> lines) {
  final marked = [
    for (final l in lines)
      for (final m in _marked.allMatches(l.text))
        if (!_notPaid.hasMatch(l.text.substring(0, m.start)))
          if (parsePaise(m[1]!) case final p?) (paise: p, moved: _moved.hasMatch(l.text)),
  ];
  if (marked.isNotEmpty) {
    final paise = marked.firstWhere((a) => a.moved, orElse: () => marked.first).paise;
    final other = marked.map((a) => a.paise).where((p) => p != paise).firstOrNull;
    return (paise, other, other == null);
  }
  ReceiptLine? tallest;
  for (final l in lines) {
    final m = _alone.firstMatch(l.text);
    if (m == null || _paise(m[2]!) == null) continue;
    if (tallest == null || l.bottom - l.top > tallest.bottom - tallest.top) tallest = l;
  }
  if (tallest != null) {
    final m = _alone.firstMatch(tallest.text)!;
    return m[1] != null ? (_paise(m[2]!), null, true) : _unmarked(m[2]!, tallest.shapes);
  }
  // Last, a loose number in a sentence about a payment.
  for (final l in lines.where((l) => _moved.hasMatch(l.text))) {
    var s = l.text;
    for (final p in [..._dates, _re(r'\d{1,2}:\d{2}'), _re(r'\d{6,}')]) {
      s = s.replaceAll(p, ' ');
    }
    for (final m in _re('(?<=^|\\s)($_number)(?=[.,;]?(?:\\s|\$))').allMatches(s)) {
      if (parsePaise(m[1]!) case final p?) return (p, null, false);
    }
  }
  return (null, null, false);
}

/// Digits without a sign. ₹ is often read as a 7, or not at all.
_Reading _unmarked(String digits, int? shapes) {
  final all = _paise(digits), rest = digits.substring(1);
  final certain = !RegExp(r'\.\d{3}$').hasMatch(digits);
  // Nobody writes ₹,500, so a digit before a comma is a digit.
  if (certain && (shapes == digits.length + 1 || RegExp(r'^\d,').hasMatch(digits))) return (all, null, true);
  if (!digits.startsWith('7') || !RegExp(r'^[1-9]').hasMatch(rest)) return (all, null, false);
  if (certain && shapes == digits.length) return (_paise(rest), null, true);
  return (_paise(rest), all, false);
}

/// Like [parsePaise], but a tick read as a third decimal is dropped.
int? _paise(String digits) => parsePaise(digits.replaceFirstMapped(RegExp(r'(\.\d\d)\d$'), (m) => m[1]!));

const _units = [
  'zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', 'ten', //
  'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen', 'sixteen', 'seventeen', 'eighteen', 'nineteen',
];
const _tens = ['twenty', 'thirty', 'forty', 'fifty', 'sixty', 'seventy', 'eighty', 'ninety'];
const _groups = {'thousand': 1000, 'lakh': 100000, 'lakhs': 100000, 'crore': 10000000, 'crores': 10000000};

/// "Two Hundred Thirty Six" as 23600. Null if any word is not a number.
int? wordsToPaise(String words) {
  var w = words.toLowerCase().split(RegExp('[^a-z]+')).where((x) => x.isNotEmpty).toList();
  var paise = 0;
  if (w.lastOrNull == 'paise') {
    final and = w.lastIndexOf('and');
    if (and < 0) return null;
    final p = _whole(w.sublist(and + 1, w.length - 1));
    if (p == null || p > 99) return null;
    paise = p;
    w = w.sublist(0, and);
  }
  final rupees = _whole(w);
  return rupees == null ? null : parsePaise(plain(rupees * 100 + paise));
}

int? _whole(List<String> words) {
  if (words.isEmpty) return null;
  var total = 0, part = 0;
  for (final w in words) {
    if (w == 'and') continue;
    if (_units.contains(w)) {
      part += _units.indexOf(w);
    } else if (_tens.contains(w)) {
      part += 20 + 10 * _tens.indexOf(w);
    } else if (w == 'hundred') {
      part = max(part, 1) * 100;
    } else if (_groups[w] case final size?) {
      total += max(part, 1) * size;
      part = 0;
    } else {
      return null;
    }
  }
  return total + part;
}

// ---------- name, number and date ----------

String _party(List<String> lines, bool incoming) {
  final label = incoming ? '(?:received from|paid by|from)' : '(?:paid to|sent to|transferred to|trf to|to)';
  final alone = _re('^$label\\s*:?\$'), starts = _re('^$label\\s*:?\\s+(.+)'), inside = _re('\\b$label\\s+(.+)');
  for (final (i, line) in lines.indexed) {
    final found = alone.hasMatch(line)
        ? lines.skip(i + 1).where((l) => !_alone.hasMatch(l) && !_marked.hasMatch(l)).firstOrNull
        : starts.firstMatch(line)?[1] ?? (_moved.hasMatch(line) ? inside.firstMatch(line)?.group(1) : null);
    final name = _name(found ?? '');
    if (name.isNotEmpty) return name;
  }
  return incoming ? '' : _name(_re(r';\s*([^;]+?)\s+credited').firstMatch(lines.join(' '))?[1] ?? '');
}

String _name(String s) {
  final name = s
      .replaceFirst(_re(r'\s*(?:₹|\brs\.?\s*\d|\binr\s*\d|\bon\s+(?:date\b|\d)|\bvia\b|\busing\b|\b(?:ref|refno|utr|upi)\b|(?<=\w{3})[.;](?:\s|$)).*'), '')
      .trim();
  if (name.contains('@') || !_re(r'\p{L}').hasMatch(name) || _re(r'^(?:your|a/c|acct|account|bank)\b').hasMatch(name)) return '';
  return String.fromCharCodes(name.runes.take(60));
}

/// The bank's number for the payment if shown, else the app's own.
String _reference(String text) =>
    _re(r'\b(?:utr|rrn|upi|refno|ref(?:erence)?)\b(?:\s*(?:ref(?:erence)?\b\.?|no\b\.?|number\b|id\b))*[\s.:#-]*(\d{6,30})(?![-.\w]*@)\b')
        .firstMatch(text)?[1] ??
    _re(r'\btransaction id\W*([a-z0-9]{8,60})').firstMatch(text)?[1]?.toUpperCase() ??
    '';

const _month =
    '(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|sept?(?:ember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)(?![a-z])';
final _dates = [
  _re('\\b(?<d>\\d{1,2})(?:st|nd|rd|th)?[\\s-]*(?<m>$_month)[\\s,.-]*[\'’‘]?(?<y>\\d{4}|\\d{2})?(?![\\d:])'),
  _re('\\b(?<m>$_month)\\.?\\s+(?<d>\\d{1,2})(?:st|nd|rd|th)?(?![\\d:])(?:,?\\s+(?<y>\\d{4}))?'),
  _re(r'\b(?<y>\d{4})-(?<m>\d{2})-(?<d>\d{2})\b'),
  _re(r'\b(?<d>\d{1,2})[/.-](?<m>\d{1,2})[/.-](?<y>\d{4}|\d{2})\b'),
];

/// The first real date that is not in the future, as YYYY-MM-DD. One without
/// a year is the last such day that has passed.
String? _date(String text, String today) {
  final thisYear = int.parse(today.substring(0, 4));
  String? withoutYear;
  for (final pattern in _dates) {
    for (final match in pattern.allMatches(text)) {
      final m = match.namedGroup('m')!.toLowerCase(), day = int.parse(match.namedGroup('d')!);
      final month = int.tryParse(m) ?? 'janfebmaraprmayjunjulaugsepoctnovdec'.indexOf(m.substring(0, 3)) ~/ 3 + 1;
      var year = int.tryParse(match.namedGroup('y') ?? '');
      if (year != null && year < 100) year = year >= 16 ? 2000 + year : null; // Smaller is an hour.
      String? valid(int y) {
        final d = DateTime(y, month, day), iso = isoDate(d);
        return d.month == month && d.day == day && iso.compareTo(today) <= 0 ? iso : null;
      }

      if (year == null) {
        withoutYear ??= valid(thisYear) ?? valid(thisYear - 1);
      } else if (valid(year) case final d?) {
        return d;
      }
    }
  }
  return withoutYear;
}

// ---------- pictures ----------

/// Counts the separate shapes in [box] of a picture, and any close to its
/// left, where the reader may have left out a ₹. Null when that is unclear.
int? countShapes(Uint8List rgba, int width, int height, Rect box) {
  final left = max(0, box.left.floor()), right = min(width, box.right.ceil()), top = max(0, box.top.floor()), bottom = min(height, box.bottom.ceil());
  if (left >= right || top >= bottom) return null;
  int light(int x, int y) {
    final i = (y * width + x) * 4;
    return (rgba[i] * 3 + rgba[i + 1] * 6 + rgba[i + 2]) ~/ 10;
  }

  // The paper is the commonest shade in and just around the box.
  final shades = List.filled(16, 0), tall = bottom - top, rim = tall ~/ 4;
  for (var y = max(0, top - rim); y < min(height, bottom + rim); y++) {
    for (var x = max(0, left - rim); x < min(width, right + rim); x++) {
      shades[light(x, y) >> 4]++;
    }
  }
  final paper = shades.indexOf(shades.reduce(max)) * 16 + 8;
  bool ink(int x) {
    for (var y = top; y < bottom; y++) {
      if ((light(x, y) - paper).abs() > 90) return true;
    }
    return false;
  }

  final runs = <(int, int)>[];
  int? start;
  for (var x = max(0, left - 2 * tall); x <= width; x++) {
    final on = x < width && ink(x);
    if (on) start ??= x;
    if (on || start == null) {
      if (!on && x >= right) break;
      continue;
    }
    runs.add((start, x));
    start = null;
    if (x >= right) break;
  }
  var count = 0;
  int? next;
  for (final (from, to) in runs.reversed) {
    if (from >= right) continue;
    if (to <= left && (next == null || next - to >= tall * .3)) break;
    if (to - from > tall * 1.2) return null; // Touching shapes, or a line.
    count++;
    next = from;
  }
  return count == 0 ? null : count;
}
