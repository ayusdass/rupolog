import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../ledger.dart';
import '../look.dart';
import 'common.dart';
import 'entry_form.dart';

class ExpensesScreen extends StatelessWidget {
  const ExpensesScreen({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: Scope.monthOf(context),
    builder: (context, month, _) {
      final txs = newestFirst(Scope.of(context).txs.where((t) => t.type == TxType.personal && t.date.startsWith(month)));
      return AppPage(
        title: 'Personal expenses',
        bottom: PillButton(label: 'Add purchase', icon: 'plus', kind: PillKind.glass, big: true, onTap: () => openEntry(context)),
        children: [
          const SpendingCard(size: 55),
          const SectionTitle('History'),
          if (txs.isEmpty) const EmptyNote('No purchases in this month.') else SolidList(children: [for (final t in txs) TxRow(t)]),
        ],
      );
    },
  );
}
