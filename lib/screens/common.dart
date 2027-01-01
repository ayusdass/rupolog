import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../ledger.dart';
import '../look.dart';
import '../money.dart';
import 'entry_form.dart';
import 'people.dart';
import 'transaction.dart';

Future<T?> openPage<T>(BuildContext context, Widget page) {
  // A message about the last page would cover, and block, part of this one.
  ScaffoldMessenger.of(context).removeCurrentSnackBar();
  return Navigator.push<T>(context, MaterialPageRoute(builder: (_) => Scaffold(body: page)));
}

String standing(int balance) => balance > 0
    ? 'Owes you'
    : balance < 0
    ? 'You owe'
    : 'Settled';

class EmptyNote extends StatelessWidget {
  const EmptyNote(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 26),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: type(16, color: muted),
    ),
  );
}

/// The user's own picture, else their Google one, else their first letter.
class MyAvatar extends StatelessWidget {
  const MyAvatar({super.key, required this.size});
  final double size;

  @override
  Widget build(BuildContext context) {
    final own = Scope.of(context).picture, account = Scope.sessionOf(context).account;
    return Container(
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: dark ? const Color(0x33000000) : const Color(0x80FFFFFF),
        border: Border.all(color: dark ? const Color(0x666FDCC4) : const Color(0x7300766C)),
      ),
      child: account == null
          ? SoftCircle(
              tint: mintTint,
              size: size - 7,
              child: AppIcon('person', size: size * .5, color: mintTint.color),
            )
          : Avatar(
              account.label,
              tint: mintTint,
              size: size - 7,
              picture: own != null
                  ? MemoryImage(own)
                  : account.picture.isNotEmpty
                  ? NetworkImage(account.picture)
                  : null,
            ),
    );
  }
}

/// Says that an entry was filled in from a shared receipt.
class ImportedLine extends StatelessWidget {
  const ImportedLine({super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(10, 16, 10, 0),
    child: Row(
      children: [
        AppIcon('receipt', size: 28, color: muted, stroke: 1.6),
        const SizedBox(width: 14),
        Expanded(
          child: Text('Imported from receipt', style: type(16, color: muted)),
        ),
      ],
    ),
  );
}

/// A large amount that shrinks rather than overflowing.
class BigAmount extends StatelessWidget {
  const BigAmount(this.text, {super.key, this.size = 55});
  final String text;
  final double size;
  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Text(
      shown(context, text),
      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4),
      style: type(size, weight: 700, tight: -.035, height: 1.15),
    ),
  );
}

/// An amount that counts to its new value when it changes.
class CountingAmount extends StatelessWidget {
  const CountingAmount(this.paise, {super.key, required this.size, this.format = rupees});
  final int paise;
  final double size;
  final String Function(int paise) format;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween<double>(end: paise.toDouble()),
    duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 750),
    curve: Curves.easeOutCubic,
    // Whole rupees on the way, so that the text does not jump about.
    builder: (_, now, _) => BigAmount(format(now == paise ? paise : now ~/ 100 * 100), size: size),
  );
}

/// What a transaction did to the user's money: +₹500 came in, −₹500 went out.
String moved(Tx tx) => signed(tx.type.incoming ? tx.paise : -tx.paise);

({String icon, Tint tint}) txLook(TxType type) => switch (type) {
  TxType.personal => (icon: 'bag', tint: blueTint),
  TxType.lent => (icon: 'out', tint: lentTint),
  TxType.loanRepayment => (icon: 'out', tint: repaidTint),
  TxType.borrowed => (icon: 'in', tint: borrowedTint),
  TxType.repaymentReceived => (icon: 'in', tint: gotBackTint),
};

/// The kind of transaction, as an icon on a soft glassy circle.
class TxIcon extends StatelessWidget {
  const TxIcon(this.type, {super.key});
  final TxType type;

  @override
  Widget build(BuildContext context) {
    final look = txLook(type);
    return SoftCircle(
      tint: look.tint,
      child: AppIcon(look.icon, size: 22, color: look.tint.color, stroke: 2),
    );
  }
}

class TxRow extends StatelessWidget {
  const TxRow(this.tx, {super.key, this.inPerson = false});
  final Tx tx;
  final bool inPerson;

  @override
  Widget build(BuildContext context) {
    final person = Scope.of(context).person(tx.personId), day = dayLabel(tx.date, today: Scope.today(context));
    final title = inPerson ? tx.type.label : person?.name ?? [tx.merchant, tx.note, tx.type.label].firstWhere((s) => s.isNotEmpty);
    final about = inPerson
        ? ''
        : tx.type.needsPerson
        ? tx.type.label
        : tx.merchant.isNotEmpty && tx.note.isNotEmpty
        ? tx.note
        : tx.category == 'Other'
        ? ''
        : tx.category;
    return SwipeToEdit(
      onEdit: () => openEntry(context, existing: tx),
      child: RowTile(
        leading: TxIcon(tx.type),
        title: title,
        sub: [about, day, if (inPerson) tx.note].where((s) => s.isNotEmpty).join(' · '),
        amount: moved(tx),
        onTap: () => openPage(context, TransactionScreen(tx.id)),
      ),
    );
  }
}

/// The choice in Account. Editing from the opened transaction always works.
final swipeToEdit = ValueNotifier(true);

/// A row that, once held, follows the finger to the right and, far enough, opens
/// for editing. A swipe without holding goes on turning the page.
class SwipeToEdit extends StatefulWidget {
  const SwipeToEdit({super.key, required this.onEdit, required this.child});
  final VoidCallback onEdit;
  final Widget child;

  @override
  State<SwipeToEdit> createState() => _SwipeState();
}

class _SwipeState extends State<SwipeToEdit> {
  static const _enough = 76.0;
  var _x = 0.0, _held = false;

  void _hold() {
    HapticFeedback.selectionClick();
    setState(() => _held = true);
  }

  void _move(double dx) {
    final x = dx.clamp(0.0, _enough * 1.3);
    if (x >= _enough && _x < _enough) HapticFeedback.lightImpact();
    setState(() => _x = x);
  }

  void _letGo({bool cancelled = false}) {
    final x = _x;
    setState(() {
      _x = 0;
      _held = false;
    });
    if (cancelled) return;
    if (x >= _enough) return widget.onEdit();
    if (x == 0) toast(context, 'Hold it and swipe right to edit');
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(valueListenable: swipeToEdit, builder: (context, on, _) => _row(context, on));

  Widget _row(BuildContext context, bool on) {
    final ready = _x >= _enough;
    return Semantics(
      customSemanticsActions: {const CustomSemanticsAction(label: 'Edit'): widget.onEdit},
      child: RawGestureDetector(
        excludeFromSemantics: true,
        gestures: {
          if (on)
            LongPressGestureRecognizer: GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
              // Shorter than usual, as a swipe follows it.
              () => LongPressGestureRecognizer(duration: const Duration(milliseconds: 250)),
              (r) => r
                ..onLongPressStart = ((_) => _hold())
                ..onLongPressMoveUpdate = ((d) => _move(d.offsetFromOrigin.dx))
                ..onLongPressEnd = ((_) => _letGo())
                ..onLongPressCancel = (() => _held ? _letGo(cancelled: true) : null),
            ),
        },
        child: ClipRect(
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              // A pane of glass shows that the row is held.
              Positioned.fill(
                child: AnimatedOpacity(
                  opacity: _held ? 1 : 0,
                  duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 160),
                  child: DecoratedBox(
                    decoration: BoxDecoration(gradient: mintGlass, borderRadius: BorderRadius.circular(18)),
                  ),
                ),
              ),
              if (_x > 0)
                Container(
                  width: 58,
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(gradient: ready ? null : glassTint, color: ready ? fill : null, borderRadius: BorderRadius.circular(23)),
                  child: AppIcon('pen', size: 23, color: ready ? Colors.white : teal, stroke: 2),
                ),
              AnimatedContainer(
                duration: _held || MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                transform: Matrix4.translationValues(_x, 0, 0),
                child: widget.child,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tells apart people who share a name. Null when the name is enough.
String? twinNote(List<Person> people, Person person) {
  if (!people.any((p) => p.id != person.id && !p.archived && p.name.toLowerCase() == person.name.toLowerCase())) return null;
  final digits = person.phone.replaceAll(RegExp(r'\D'), '');
  return digits.length < 4 ? 'No number' : 'Number ending ${digits.substring(digits.length - 4)}';
}

class PersonRow extends StatelessWidget {
  const PersonRow(this.person, {super.key, this.onTap});
  final Person person;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final data = Scope.of(context), balance = balanceOf(data.txs, person.id);
    return RowTile(
      leading: Avatar(person.name),
      title: person.name,
      sub: twinNote(data.people, person),
      amount: signed(balance),
      amountSub: standing(balance),
      onTap: onTap ?? () => openPage(context, PersonScreen(person.id)),
    );
  }
}

/// The spending card with its month selector, shared by Home and Personal expenses.
class SpendingCard extends StatelessWidget {
  const SpendingCard({super.key, this.size = 47, this.extra});
  final double size;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final chosen = Scope.monthOf(context), data = Scope.of(context), txs = data.txs, budget = data.budget;
    return ValueListenableBuilder(
      valueListenable: chosen,
      builder: (context, month, _) {
        final today = Scope.today(context);
        return GlassCard(
          main: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(child: Text('Monthly Spending', style: type(17.5, weight: 600, tight: -.01))),
                        const _Eye(),
                      ],
                    ),
                    Pressable(
                      onTap: () => _pickMonth(context, chosen, today, txs),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Center(
                          widthFactor: 1,
                          heightFactor: 1,
                          child: _GlassPill(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  monthLabel(month, today: today),
                                  semanticsLabel: '${monthLabel(month, today: today)}, change month',
                                  style: type(15, weight: 600),
                                ),
                                const SizedBox(width: 5),
                                AppIcon('chev', size: 15, color: navy, stroke: 2.4),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (spendingTrend(txs, month, today: today) case final change?)
                _Beside(
                  CountingAmount(spentIn(txs, month), size: size),
                  _Trend(change, than: today.startsWith(month) ? 'last month' : monthLabel(monthBefore(month), today: today)),
                )
              else
                CountingAmount(spentIn(txs, month), size: size),
              if (budget > 0 && today.startsWith(month)) BudgetLine(spent: spentIn(txs, month), budget: budget),
              ?extra,
            ],
          ),
        );
      },
    );
  }

  static Future<void> _pickMonth(BuildContext context, ValueNotifier<String> chosen, String today, List<Tx> txs) async {
    // Only months with something in them, so a new user starts with this one.
    final months = {today.substring(0, 7), for (final t in txs) t.date.substring(0, 7)}.toList()..sort((a, b) => b.compareTo(a));
    final picked = await showSheet<String>(
      context,
      title: 'Spending in',
      text: 'Balances always stay current.',
      children: (context, _) => [
        for (final m in months)
          OptionRow(
            label: monthLabel(m, today: today),
            sub: rupees(spentIn(txs, m)),
            selected: m == chosen.value,
            onTap: () => Navigator.pop(context, m),
          ),
      ],
    );
    if (picked != null) chosen.value = picked;
  }
}

/// Hides or shows every amount in the app.
class _Eye extends StatelessWidget {
  const _Eye();

  @override
  Widget build(BuildContext context) {
    final hidden = HideAmounts.of(context)!;
    return Pressable(
      onTap: () => Scope.deviceOf(context).writeHidden(hidden.value = !hidden.value),
      semanticLabel: hidden.value ? 'Show amounts' : 'Hide amounts',
      radius: 24,
      child: SizedBox.square(
        dimension: 48,
        child: Center(child: AppIcon(hidden.value ? 'eyeoff' : 'eye', size: 21, color: onCard(muted))),
      ),
    );
  }
}

class _GlassPill extends StatelessWidget {
  const _GlassPill({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: dark ? const Color(0x2EFFFFFF) : const Color(0xB3FFFFFF)),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: dark ? const [Color(0x2E000000), Color(0x40000000)] : const [Color(0xCCFFFFFF), Color(0x66FFFFFF)],
      ),
    ),
    child: child,
  );
}

class _Trend extends StatelessWidget {
  const _Trend(this.change, {required this.than});
  final int change;
  final String than;

  @override
  Widget build(BuildContext context) {
    final by = change.abs() > 999 ? '999%+' : '${change.abs()}%';
    return Semantics(
      label: change == 0 ? 'Same as $than' : '$by ${change < 0 ? 'less' : 'more'} than $than',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _GlassPill(
            child: Text(change == 0 ? 'Same' : '${change < 0 ? '↓' : '↑'} $by', style: type(14.5, weight: 600, color: onCard(change < 0 ? teal : inkSoft))),
          ),
          const SizedBox(height: 3),
          Text('${change == 0 ? 'as' : 'vs'} $than', style: type(12.5, color: onCard(inkSoft))),
        ],
      ),
    );
  }
}

/// The amount with [end] at its right, or below it when the text is very large.
class _Beside extends StatelessWidget {
  const _Beside(this.amount, this.end);
  final Widget amount, end;

  @override
  Widget build(BuildContext context) => MediaQuery.textScalerOf(context).scale(1) > 1.3
      ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [amount, const SizedBox(height: 4), end])
      : Row(
          children: [
            Expanded(
              child: Align(alignment: Alignment.centerLeft, child: amount),
            ),
            const SizedBox(width: 10),
            end,
          ],
        );
}

/// A thin bar and what is left of the month's budget.
class BudgetLine extends StatelessWidget {
  const BudgetLine({super.key, required this.spent, required this.budget});
  final int spent, budget;

  @override
  Widget build(BuildContext context) {
    final over = budgetLevel(spent, budget) == BudgetLevel.over, color = over ? redOnCard : onCard(inkSoft);
    return Padding(
      padding: const EdgeInsets.only(top: 8, right: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Container(
              height: 7,
              color: dark ? const Color(0x33FFFFFF) : const Color(0x1F10233D),
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: over ? 1 : spent / budget,
                child: ColoredBox(color: over ? redOnCard : (dark ? Colors.white : teal), child: const SizedBox.expand()),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              if (over) ...[AppIcon('warn', size: 18, color: color, stroke: 2), const SizedBox(width: 6)],
              Expanded(
                child: Text(
                  shown(context, over ? 'Over your ${rupees(budget)} budget by ${rupees(spent - budget)}' : '${rupees(budget - spent)} remaining'),
                  style: type(14.5, weight: over ? 600 : 400, color: color, height: 1.35),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<String?> pickCategory(BuildContext context, String current) => showSheet<String>(
  context,
  title: 'Category',
  children: (context, _) => [for (final c in categories) OptionRow(label: c, selected: c == current, onTap: () => Navigator.pop(context, c))],
);

/// A few short choices side by side, under the row that names them.
class Choices<T> extends StatelessWidget {
  const Choices(this.all, {super.key, required this.now, required this.onTap});
  final Map<T, String> all;
  final T now;
  final ValueChanged<T> onTap;

  Widget _choice(T value, String label) {
    final on = value == now;
    return Expanded(
      flex: label.length > 8 ? 5 : 3,
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: on,
        child: Pressable(
          onTap: () => onTap(value),
          radius: 15,
          // A drop of glass on the chosen one.
          decoration: on
              ? BoxDecoration(
                  gradient: mintGlass,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: edge),
                  boxShadow: glow(0x263F9AA5, 8, 3),
                )
              : const BoxDecoration(),
          child: SizedBox(
            height: 48,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: type(15, weight: on ? 600 : 500, color: on ? tealInk : inkSoft),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(color: mist, borderRadius: BorderRadius.circular(18)),
    child: Row(children: [for (final e in all.entries) _choice(e.key, e.value)]),
  );
}

/// Hands a file with someone's records to them, to keep or send.
Future<void> saveFile(BuildContext context, String name, Uint8List bytes) async {
  final device = Scope.deviceOf(context), ok = await Scope.lockOf(context).visit(() => device.saveCopy(name, bytes));
  if (!context.mounted) return;
  if (!ok) return toast(context, 'The file could not be saved. Please try again.');
  if (device.inBrowser) toast(context, 'Saved in your downloads. Keep the file private.');
}
