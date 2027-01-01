import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../ledger.dart';
import '../look.dart';
import '../money.dart';
import 'common.dart';
import 'entry_form.dart';
import 'people.dart';

class TransactionScreen extends StatelessWidget {
  const TransactionScreen(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context) {
    final data = Scope.of(context), tx = data.txs.where((t) => t.id == id).firstOrNull;
    if (tx == null) return const AppPage(title: 'Transaction', children: [EmptyNote('This transaction was deleted.')]);
    final person = data.person(tx.personId), who = person?.name ?? tx.merchant, balance = person == null ? 0 : balanceOf(data.txs, person.id);
    Future<void> edit() async {
      final deleted = await openEntry(context, existing: tx);
      if (deleted == true && context.mounted) Navigator.pop(context);
    }

    return AppPage(
      title: 'Transaction',
      trailing: IconAction('pen', label: 'Edit transaction', onTap: edit),
      bottom: PillButton(label: 'Edit', big: true, onTap: edit),
      children: [
        GlassCard(
          main: true,
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(who.isEmpty ? tx.type.label : '${tx.type.incoming ? 'Received from' : 'Paid to'} $who', style: type(18.5, weight: 600)),
              BigAmount(moved(tx)),
              Text(
                dayLabel(tx.date, today: Scope.today(context)),
                style: type(15.5, color: onCard(muted)),
              ),
            ],
          ),
        ),
        if (person != null) ...[
          const SizedBox(height: 16),
          SolidList(
            children: [
              RowTile(
                leading: Avatar(person.name),
                title: 'Open ${person.name}’s account',
                sub: '${standing(balance)}${balance == 0 ? '' : ' ${rupees(balance.abs())}'}',
                end: AppIcon('right', size: 20, color: navy, stroke: 2),
                onTap: () => openPage(context, PersonScreen(person.id)),
              ),
            ],
          ),
        ],
        if (tx.imported) const ImportedLine(),
        const SectionTitle('Details'),
        SolidList(
          children: [
            RowTile(leading: TxIcon(tx.type), title: tx.type.label, sub: 'Payment type'),
            if (tx.note.isNotEmpty) RowTile(leading: const AppIcon('pen'), title: tx.note, sub: 'Note'),
            if (tx.type == TxType.personal) RowTile(leading: const AppIcon('tag'), title: tx.category.isEmpty ? 'Other' : tx.category, sub: 'Category'),
            if (tx.billPaise case final bill?)
              RowTile(
                leading: const AppIcon('users'),
                title: 'Split ${tx.billWays} ways',
                sub: 'Whole bill ${rupees(bill)}. Editing this entry does not change the others.',
              ),
            if (tx.subscriptionId != null) const RowTile(leading: AppIcon('loop'), title: 'Added by a subscription'),
          ],
        ),
      ],
    );
  }
}

String typeIcon(TxType t) => switch (t) {
  TxType.personal => 'bag',
  TxType.lent || TxType.borrowed => 'users',
  _ => 'coins',
};
