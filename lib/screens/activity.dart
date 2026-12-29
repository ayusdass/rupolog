import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../ledger.dart';
import '../look.dart';
import 'common.dart';

class ActivityScreen extends StatelessWidget {
  const ActivityScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final txs = newestFirst(Scope.of(context).txs), today = Scope.today(context);
    final months = <String, List<Tx>>{};
    for (final t in txs) {
      (months[t.date.substring(0, 7)] ??= []).add(t);
    }
    return Backdrop(
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 0, 16, dockSpace + MediaQuery.paddingOf(context).bottom),
          children: [
            const PageHeader(title: 'Activity', back: false),
            if (txs.isEmpty) const EmptyNote('No transactions yet. Tap + to add your first.'),
            for (final MapEntry(:key, :value) in months.entries) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
                child: Semantics(
                  header: true,
                  child: Text(
                    monthLabel(key, today: today),
                    style: type(16, weight: 600, color: muted),
                  ),
                ),
              ),
              SolidList(children: [for (final t in value) TxRow(t)]),
            ],
          ],
        ),
      ),
    );
  }
}
