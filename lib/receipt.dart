import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'ledger.dart';
import 'money.dart';

/// One line of a receipt and where it was. [afterSign] is how many shapes
/// follow a ₹ clearly drawn there, which the reader itself never recognises.
class ReceiptLine {
  const ReceiptLine(this.text, {required this.left, required this.top, required this.right, required this.bottom, this.afterSign});
  final String text;
  final double left, top, right, bottom;
  final int? afterSign;
}

/// [unclear] is a finished payment that also mentions something going wrong.
enum ReceiptStatus { paid, failed, pending, setUp, unclear }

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
List<ReceiptLine> linesOf(String text) {
  final lines = [for (final l in text.split('\n')) _tidy(l)].where((l) => l.isNotEmpty);
  return [for (final (i, l) in lines.indexed) ReceiptLine(l, left: 0, top: i * 2, right: 1, bottom: i * 2 + 1)];
}

/// Any app can share anything, and the patterns below are slow on long lines.
String _tidy(String line) {
  final s = line.split(RegExp(r'\s')).where((w) => w.isNotEmpty && !w.contains('://')).join(' ');
  return s.length > 500 ? s.substring(0, 500) : s;
}

final _notes = _re(r'^(?:notes?|message|remarks?)\s*:');
final _failed = _re(
  r'\b(?:fail(?:ed|ure|s)?|declined|unsuccessful|cancell?ed|rejected|reversed|timed out|expired|incomplete|unable to)\b'
  r"|(?:\bnot|n['’]t)(?: \w+){0,3} (?:complet|process|success|go through)",
);
final _pending = _re(
  r'(?<!\bno )\bpending\b|\b(?:processing(?! fee)|in progress|under process|awaiting|waiting for (?:confirmation|approval|bank|payment)'
  r'|initiated|on hold|scheduled|requested|will be (?:debited|charged)|is due)\b',
);
final _setUp = _re(r'\bset ?up success|\b(?:mandate|autopay) (?:was |is )?(?:successfully )?(?:created|registered|approved|set ?up)|\bwill be automatically');

/// Words that only a payment that went through has.
final _done = RegExp(
  r'\b(?:transaction|payment|transfer) (?:was |is )?successful|\bpaid successfully\b|\byou paid\b|\bmoney received\b|\brefund\b.*\bcredited\b'
  r'|^(?:paid|sent) (?:₹|rs|inr|\d)',
  caseSensitive: false,
  multiLine: true,
);
final _toMe = _re(r'\b(?:paid|sent|transferred)(?: (?:to|₹\S*|rs\.?\S*|inr|[\d.,]+))* (?:you\b|to your (?:a/c|account|bank))|\bmoney received\b|\bcr\.? to\b');
final _out = _re(r'\b(?:debited|deducted)\b|\b(?:paid|sent) to\b|\byou paid\b|\bpaid successfully\b');
final _in = _re(r'\b(?:received|credited)\b');
final _side = RegExp(r'^(from|to)\b', caseSensitive: false, multiLine: true);
final _moved = _re(r'\b(?:paid|sent|debited|credited|received|transferred|cr\.? to)\b');

Receipt readReceipt(List<ReceiptLine> lines, {required String today}) {
  final ordered = [
    for (final l in _readingOrder(lines).take(200))
      ReceiptLine(_tidy(l.text), left: l.left, top: l.top, right: l.right, bottom: l.bottom, afterSign: l.afterSign),
  ];
  final texts = [for (final l in ordered) l.text], text = texts.join('\n');
  final said = texts.where((t) => !_notes.hasMatch(t)).join('\n'), flat = said.replaceAll('\n', ' ');
  // Without any of these words, the first of From and To tells.
  final incoming =
      _toMe.hasMatch(flat) ||
      !_out.hasMatch(flat) && (_in.hasMatch(flat) || !_moved.hasMatch(flat) && _side.firstMatch(said)?.group(1)?.toLowerCase() == 'from');
  final trouble = _failed.hasMatch(flat)
      ? ReceiptStatus.failed
      : _setUp.hasMatch(flat)
      ? ReceiptStatus.setUp
      : _pending.hasMatch(flat)
      ? ReceiptStatus.pending
      : ReceiptStatus.paid;
  final (paise, otherPaise, sure) = _amount(ordered, text);
  return Receipt(
    status: trouble != ReceiptStatus.paid && trouble != ReceiptStatus.setUp && _done.hasMatch(said) ? ReceiptStatus.unclear : trouble,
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
          if (_times(m[1]!, l.text.substring(m.end)) case final p?) (paise: p, moved: _moved.hasMatch(l.text)),
  ];
  final alone = _standing(lines);
  if (marked.isEmpty) return alone ?? _loose(lines);
  final all = marked.map((a) => a.paise).toSet();
  var paise = marked.firstWhere((a) => a.moved, orElse: () => marked.first).paise;
  if (alone case (final own?, final other, _)) {
    // "Rs.100 off" in an advert must not beat the amount itself.
    if (!all.contains(own) && !all.contains(other)) return (own, paise, false);
    paise = all.contains(own) ? own : other!;
  }
  final other = all.where((p) => p != paise).firstOrNull;
  return (paise, other, other == null);
}

int? _times(String digits, String after) {
  final p = parsePaise(digits), word = _re(r'^\s*(lakh|lac|crore)s?\b').firstMatch(after)?[1]?.toLowerCase();
  return p == null || word == null ? p : parsePaise(plain(p * (word == 'crore' ? 10000000 : 100000)));
}

/// The largest line that is only an amount.
_Reading? _standing(List<ReceiptLine> lines) {
  ReceiptLine? tallest;
  for (final l in lines) {
    final m = _alone.firstMatch(l.text);
    if (m == null || _paise(m[2]!) == null) continue;
    if (tallest == null || l.bottom - l.top > tallest.bottom - tallest.top) tallest = l;
  }
  if (tallest == null) return null;
  final m = _alone.firstMatch(tallest.text)!;
  return m[1] != null ? (_paise(m[2]!), null, true) : _unmarked(m[2]!, tallest.afterSign);
}

/// A number in a sentence about a payment.
_Reading _loose(List<ReceiptLine> lines) {
  for (final l in lines.where((l) => _moved.hasMatch(l.text))) {
    var s = l.text;
    for (final p in [..._dates, _re(r'\d{1,2}:\d{2}'), _re(r'\d{6,}'), _re(r'\b(?:a/c|acct?|account|card)(?: no\.?)? ?[x*\d]+')]) {
      s = s.replaceAll(p, ' ');
    }
    for (final m in _re('(?<=^|\\s)($_number)(?=[.,;]?(?:\\s|\$))').allMatches(s)) {
      if (parsePaise(m[1]!) case final p?) return (p, null, false);
    }
  }
  return (null, null, false);
}

/// Digits without a sign. ₹ is often read as a 7, or not at all.
_Reading _unmarked(String digits, int? afterSign) {
  final all = _paise(digits), rest = digits.substring(1), maybeSign = RegExp(r'^7[1-9]').hasMatch(digits);
  if (!RegExp(r'\.\d{3}$').hasMatch(digits)) {
    // Nobody writes ₹,500, so a digit before a comma is a digit.
    if (afterSign == digits.length || RegExp(r'^\d,').hasMatch(digits)) return (all, null, true);
    if (afterSign == digits.length - 1 && maybeSign) return (_paise(rest), null, true);
  }
  return maybeSign ? (_paise(rest), all, false) : (all, null, false);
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
    var found = starts.firstMatch(line)?[1] ?? '';
    if (alone.hasMatch(line)) {
      final next = lines.skip(i + 1).where((l) => !_alone.hasMatch(l) && !_marked.hasMatch(l)).take(2).toList();
      // The initials in a round picture can come before the name.
      found = (next.length == 2 && RegExp(r'^[A-Z]{1,2}$').hasMatch(next.first) ? next.last : next.firstOrNull) ?? '';
    } else if (found.isEmpty && _moved.hasMatch(line)) {
      found = (inside.firstMatch(line)?[1] ?? '').replaceFirst(_around, '');
    }
    final name = _name(found);
    if (name.isNotEmpty) return name;
  }
  final last = incoming ? _re(r'^(.+?)(?: has)? (?:paid|sent|transferred)\b') : _re(r';\s*([^;]+?)\s+credited');
  return lines.map((l) => _name(last.firstMatch(l)?[1] ?? '')).firstWhere((n) => n.isNotEmpty, orElse: () => '');
}

/// What follows a name in a sentence.
final _around = _re(r'\s+(?:on (?:google|phonepe|paytm|bhim|whatsapp|upi)|from|for|successfully)\b.*');
final _notName = _re(
  r'^(?:you|your|a/c|acct|account|bank (?:account|a/c)|banking name|upi id|transfer details|payment details|details|transaction id|debited from|credited to)\b'
  r'|^\+|[@•]',
);

String _name(String s) {
  final name = s
      .replaceFirst(
        _re(r'\s*(?:₹|\brs\.?\s*\d|\binr\s*\d|\bon\s+(?:date\b|\d)|\bvia\b|\busing\b|\b(?:ref|refno|utr|upi)\b(?! id)|(?<=\w{3})[.;](?:\s|$)).*'),
        '',
      )
      .trim();
  if (_notName.hasMatch(name) || !_re(r'\p{L}').hasMatch(name)) return '';
  return String.fromCharCodes(name.runes.take(60));
}

/// The bank's number for the payment if shown, else the app's own.
String _reference(String text) =>
    _re(r'\b(?:utr|rrn|upi|refno|ref(?:erence)?)\b(?:\s*(?:ref(?:erence)?\b\.?|no\b\.?|number\b|id\b))*[\s.:#-]*(\d{6,30})(?![-.\w]*@)\b')
        .firstMatch(text)?[1] ??
    _re(r'\btransaction id\W*(?=[a-z]*\d)([a-z0-9]{8,60})').firstMatch(text)?[1]?.toUpperCase() ??
    '';

const _month =
    '(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|sept?(?:ember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)(?![a-z])';
final _dates = [
  _re('\\b(?<d>\\d{1,2})(?:st|nd|rd|th)?[\\s-]*(?<m>$_month)[\\s,.-]*[\'’‘]?(?<y>\\d{4}|\\d{2})?(?!\\d|[:.]\\d)'),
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

/// Counts the shapes after the ₹ in [box] of a picture, or just left of it,
/// where the reader may have left it out. Null unless a ₹ is clearly there.
int? shapesAfterSign(Uint8List rgba, int width, int height, Rect box) {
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
  var strongest = 0;
  for (var y = top; y < bottom; y++) {
    for (var x = left; x < right; x++) {
      strongest = max(strongest, (light(x, y) - paper).abs());
    }
  }
  if (strongest < 60) return null;
  bool dot(int x, int y) => (light(x, y) - paper).abs() * 2 > strongest;
  bool ink(int x) {
    for (var y = top; y < bottom; y++) {
      if (dot(x, y)) return true;
    }
    return false;
  }

  /// ₹ has two bars across its upper half, and a bold one's curve can add a
  /// third. A 7, the digit it is taken for, has one.
  bool isSign(int from, int to) {
    final full = [
      for (var y = top; y < bottom; y++)
        [
              for (var x = from; x < to; x++)
                if (dot(x, y)) x,
            ].length /
            (to - from),
    ];
    final first = full.indexWhere((f) => f > 0), last = full.lastIndexWhere((f) => f > 0);
    var bars = 0, onBar = false;
    for (var i = first; i <= (first + last) / 2; i++) {
      if (full[i] >= .75 && !onBar) bars++;
      onBar = full[i] >= .75;
    }
    return bars >= 2;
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
  var count = -1;
  (int, int)? first;
  for (final run in runs.reversed) {
    final (from, to) = run;
    if (from >= right) continue;
    if (to <= left && (first == null || first.$1 - to >= tall * .3)) break;
    if (to - from >= tall) return null; // Touching shapes, or a line.
    count++;
    first = run;
  }
  return first != null && isSign(first.$1, first.$2) ? count : null;
}
