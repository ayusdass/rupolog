import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../ledger.dart';
import '../look.dart';
import '../money.dart';
import 'people.dart';
import 'transaction.dart';

Future<T?> openPage<T>(BuildContext context, Widget page) => Navigator.push<T>(context, MaterialPageRoute(builder: (_) => Scaffold(body: page)));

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
        : tx.merchant.isEmpty
        ? ''
        : tx.note;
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

class PersonRow extends StatelessWidget {
  const PersonRow(this.person, {super.key, this.onTap});
  final Person person;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final data = Scope.of(context), balance = balanceOf(data.txs, person.id);
    final twin = data.people.any((p) => p.id != person.id && !p.archived && p.name.toLowerCase() == person.name.toLowerCase());
    final digits = person.phone.replaceAll(RegExp(r'\D'), '');
    return RowTile(
      leading: Avatar(person.name),
      title: person.name,
      sub: !twin
          ? null
          : digits.length < 4
          ? 'No number'
          : 'Number ending ${digits.substring(digits.length - 4)}',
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
    final chosen = Scope.monthOf(context), txs = Scope.of(context).txs;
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
