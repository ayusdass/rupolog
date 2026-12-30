import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../ledger.dart';
import '../look.dart';
import '../money.dart';
import 'account.dart';
import 'common.dart';
import 'expenses.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onSeeAll});
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final txs = Scope.of(context).txs, sum = totals(txs), recent = newestFirst(txs).take(5);
    Widget total(String label, int paise) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: type(15.5, color: const Color(0xFF2C4053))),
          CountingAmount(paise, format: signed, size: 27),
        ],
      ),
    );
    return AppPage(
      title: 'Overview',
      back: false,
      trailing: Pressable(
        onTap: () => openPage(context, const AccountScreen()),
        semanticLabel: 'Account and settings',
        radius: 24,
        child: const SizedBox.square(dimension: 48, child: Center(child: MyAvatar(size: 44))),
      ),
      bottomSpace: dockSpace,
      children: [
        SpendingCard(
          extra: Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.only(top: 15),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Color(0x997FA3AC))),
            ),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  total('To receive', sum.receive),
                  const VerticalDivider(width: 28, thickness: 1, color: Color(0x997FA3AC)),
                  total('To pay', sum.pay),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        SolidList(
          children: [
            RowTile(
              dense: true,
              leading: const AppIcon('bag', size: 25),
              title: 'Personal',
              end: const AppIcon('right', size: 20, color: navy, stroke: 2),
              onTap: () => openPage(context, const ExpensesScreen()),
            ),
          ],
        ),
        FadeToWhite(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(
                'Recent transactions',
                trailing: recent.isEmpty
                    ? null
                    : Pressable(
                        onTap: onSeeAll,
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 48),
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Text('See all', style: type(16, weight: 600, color: teal)),
                        ),
                      ),
              ),
              if (recent.isEmpty)
                const EmptyNote('No transactions yet. Tap + to add your first.')
              else
                SolidList(bleed: true, inset: 60, children: [for (final t in recent) TxRow(t)]),
            ],
          ),
        ),
        const SizedBox(height: 24),
        GlassCard(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 22),
          child: Text(
            'Every rupee counts,\nso count every rupee.',
            textAlign: TextAlign.center,
            style: type(29, weight: 600, color: const Color(0xFF005F57), height: 1.25).copyWith(fontFamily: 'Dancing Script', letterSpacing: 0),
          ),
        ),
      ],
    );
  }
}
