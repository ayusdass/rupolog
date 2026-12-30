import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../ledger.dart';
import '../look.dart';
import '../money.dart';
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
    return Avatar(
      account.label,
      size: size,
      picture: own != null
          ? MemoryImage(own)
          : account.picture.isNotEmpty
          ? NetworkImage(account.picture)
          : null,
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
        const AppIcon('receipt', size: 28, color: muted, stroke: 1.6),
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
    child: Text(text, textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4), style: type(size, weight: 700, tight: -.035, height: 1.15)),
  );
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
    return RowTile(
      leading: AppIcon(
        tx.type == TxType.personal
            ? 'bag'
            : tx.type.incoming
            ? 'down'
            : 'up',
      ),
      title: title,
      sub: [about, day, if (inPerson) tx.note].where((s) => s.isNotEmpty).join(' · '),
      amount: rupees(tx.paise),
      onTap: () => openPage(context, TransactionScreen(tx.id)),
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Pressable(
                onTap: () => _pickMonth(context, chosen, today, txs),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          today.startsWith(month) ? 'Spent this month' : 'Spent in ${monthLabel(month, today: today)}',
                          style: type(18.5, weight: 600, tight: -.01),
                        ),
                      ),
                      const SizedBox(width: 10),
                      const AppIcon('chev', size: 22, color: navy, stroke: 2),
                    ],
                  ),
                ),
              ),
              BigAmount(rupees(spentIn(txs, month)), size: size),
              if (budget > 0 && today.startsWith(month)) BudgetLine(spent: spentIn(txs, month), budget: budget),
              ?extra,
            ],
          ),
        );
      },
    );
  }

  static Future<void> _pickMonth(BuildContext context, ValueNotifier<String> chosen, String today, List<Tx> txs) async {
    final now = DateTime.parse(today);
    final months = {
      for (var i = 0; i < 12; i++) isoDate(DateTime(now.year, now.month - i)).substring(0, 7),
      for (final t in txs) t.date.substring(0, 7),
    }.toList()..sort((a, b) => b.compareTo(a));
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

/// A thin bar and what is left of the month's budget.
class BudgetLine extends StatelessWidget {
  const BudgetLine({super.key, required this.spent, required this.budget});
  final int spent, budget;

  @override
  Widget build(BuildContext context) {
    final level = budgetLevel(spent, budget), over = level == BudgetLevel.over;
    final left = '${rupees(budget - spent)} left of ${rupees(budget)}';
    final color = over
        ? red
        : level == BudgetLevel.close
        ? navy
        : const Color(0xFF2C4053);
    return Padding(
      padding: const EdgeInsets.only(top: 8, right: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Container(
              height: 7,
              color: const Color(0x1F10233D),
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: over ? 1 : spent / budget,
                child: ColoredBox(color: over ? red : teal, child: const SizedBox.expand()),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              if (level != BudgetLevel.fine) ...[AppIcon('warn', size: 18, color: color, stroke: 2), const SizedBox(width: 6)],
              Expanded(
                child: Text(switch (level) {
                  BudgetLevel.over => 'Over your ${rupees(budget)} budget by ${rupees(spent - budget)}',
                  BudgetLevel.close => 'Close to budget: $left',
                  BudgetLevel.fine => left,
                }, style: type(14.5, weight: level == BudgetLevel.fine ? 400 : 600, color: color, height: 1.35)),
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
