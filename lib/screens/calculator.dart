import 'package:material_ui/material_ui.dart';

import '../look.dart';
import '../money.dart';

const _signs = {'+': '+', '-': '−', '*': '×', '/': '÷'};
const _mostPaise = 99999999999;

/// Adds up several items. Returns paise, or null when cancelled.
Future<int?> showCalculator(BuildContext context, {int? start}) {
  var sum = start == null ? '' : plain(start);
  var fresh = true; // the next digit starts a new number
  void press(String key) {
    final wasFresh = fresh;
    fresh = false;
    switch (key) {
      case 'C':
        sum = '';
      case '<':
        if (sum.isNotEmpty) sum = sum.substring(0, sum.length - 1);
      case '=':
        final v = calculate(sum);
        if (v != null && v > 0) {
          sum = plain(v);
          fresh = true;
        }
      case '+' || '-' || '*' || '/':
        if (sum.isNotEmpty) sum = sum.replaceFirst(RegExp(r'[-+*/.]$'), '') + key;
      default:
        final base = wasFresh ? '' : sum, number = RegExp(r'[\d.]*$').stringMatch(base)!;
        final next = key == '.' && number.isEmpty
            ? '0.'
            : number == '0' && key != '.'
            ? key
            : number + key;
        if (RegExp(r'^\d{1,9}(\.\d{0,3})?$').hasMatch(next) && base.length < 80) sum = base.substring(0, base.length - number.length) + next;
    }
  }

  return showSheet<int>(
    context,
    title: 'Calculator',
    children: (context, setState) {
      final value = calculate(sum);
      final problem = sum.isEmpty || RegExp(r'^[\d.]*$').hasMatch(sum) && (value ?? 0) == 0
          ? null
          : value == null
          ? 'You cannot divide by zero.'
          : value <= 0
          ? 'The total must be above ₹0.'
          : value > _mostPaise
          ? 'That amount is too large.'
          : null;
      final usable = problem == null && value != null && value > 0;
      Widget key(String k, String face, {String? says, bool sign = false}) => Padding(
        padding: const EdgeInsets.all(4),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: sign ? (dark ? mintTint.back : const Color(0xFFD9F1EE)) : (dark ? button : Colors.white),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: hairline),
          ),
          child: Pressable(
            key: ValueKey('calc$k'),
            radius: 15,
            semanticLabel: says ?? face,
            onTap: () => setState(() => press(k)),
            child: SizedBox(
              height: 50,
              child: Center(
                child: Text(
                  face,
                  textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4),
                  style: type(22, weight: 600, color: sign ? (dark ? mintTint.color : const Color(0xFF00594F)) : navy),
                ),
              ),
            ),
          ),
        ),
      );
      const rows = [
        [('C', 'C', 'Clear'), ('<', '⌫', 'Delete last'), ('/', '÷', 'Divide'), ('*', '×', 'Multiply')],
        [('7', '7', null), ('8', '8', null), ('9', '9', null), ('-', '−', 'Minus')],
        [('4', '4', null), ('5', '5', null), ('6', '6', null), ('+', '+', 'Plus')],
        [('1', '1', null), ('2', '2', null), ('3', '3', null), ('=', '=', 'Equals')],
      ];
      return [
        Container(
          margin: const EdgeInsets.only(top: 6, bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: dark ? paper : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: fieldEdge),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                sum.isEmpty ? 'Add up your items' : sum.replaceAllMapped(RegExp(r'[-+*/]'), (m) => ' ${_signs[m[0]]} ').trim(),
                textAlign: TextAlign.right,
                style: type(17, color: muted),
              ),
              Semantics(
                liveRegion: true,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(problem == null ? rupees(value ?? 0) : '–', style: type(34, weight: 700, tight: -.03)),
                ),
              ),
            ],
          ),
        ),
        for (final row in rows)
          Row(
            children: [
              for (final (k, face, says) in row)
                Expanded(
                  child: key(k, face, says: says, sign: says != null),
                ),
            ],
          ),
        Row(
          children: [
            Expanded(flex: 2, child: key('0', '0')),
            Expanded(flex: 2, child: key('.', '.', says: 'Point')),
          ],
        ),
        if (problem != null) FieldWarning(problem),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              flex: 13,
              child: PillButton(label: usable ? 'Use ${rupees(value)}' : 'Use total', onTap: usable ? () => Navigator.pop(context, value) : null),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 10,
              child: PillButton(label: 'Cancel', kind: PillKind.plain, onTap: () => Navigator.pop(context)),
            ),
          ],
        ),
      ];
    },
  );
}
