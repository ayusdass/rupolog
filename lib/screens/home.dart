import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../ledger.dart';
import '../look.dart';
import '../money.dart';
import 'account.dart';
import 'common.dart';
import 'footer.dart';
import 'home_tip.dart';
import 'expenses.dart';
import 'sign_in.dart';
import 'update.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onSeeAll});
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final txs = Scope.of(context).txs, sum = totals(txs), two = MediaQuery.sizeOf(context).width >= 1120, recent = newestFirst(txs).take(two ? 8 : 5);
    Widget total(String label, int paise) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: type(15.5, color: onCard(inkSoft))),
          CountingAmount(paise, format: signed, size: 27),
        ],
      ),
    );
    final spending = SpendingCard(
      extra: Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.only(top: 15),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: dark ? const Color(0x33FFFFFF) : const Color(0x997FA3AC))),
        ),
        child: IntrinsicHeight(
          child: Row(
            children: [
              total('To receive', sum.receive),
              VerticalDivider(width: 28, thickness: 1, color: dark ? const Color(0x33FFFFFF) : const Color(0x997FA3AC)),
              total('To pay', sum.pay),
            ],
          ),
        ),
      ),
    );
    final personal = SolidList(
      children: [
        RowTile(
          dense: true,
          leading: const AppIcon('bag', size: 25),
          title: 'Personal',
          end: AppIcon('right', size: 20, color: navy, stroke: 2),
          onTap: () => openPage(context, const ExpensesScreen()),
        ),
      ],
    );
    final quote = GlassCard(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 22),
      child: Text(
        'Every rupee counts,\nso count every rupee.',
        textAlign: TextAlign.center,
        style: type(29, weight: 600, color: mintTint.color, height: 1.25).copyWith(fontFamily: 'Dancing Script', letterSpacing: 0),
      ),
    );
    final title = SectionTitle(
      'Recent transactions',
      trailing: recent.isEmpty
          ? null
          : Pressable(
              onTap: onSeeAll,
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text('See all', style: type(16, weight: 600, color: tealInk)),
              ),
            ),
    );
    final rows = recent.isEmpty
        ? Column(
            children: [
              const EmptyNote('No transactions yet. Tap + to add your first.'),
              if (Scope.of(context).guest)
                PillButton(label: 'Sign in to see your records', kind: PillKind.plain, onTap: () => signedIn(context, saving: false)),
            ],
          )
        : SolidList(bleed: !isWide(context), inset: 60, children: [for (final t in recent) TxRow(t)]);
    return AppPage(
      title: 'Overview',
      back: false,
      trailing: Pressable(
        onTap: () => openPage(context, const AccountScreen()),
        semanticLabel: 'Account and settings',
        radius: 24,
        child: const SizedBox.square(dimension: 48, child: Center(child: MyAvatar(size: 44))),
      ),
      bottomSpace: tabSpace(context),
      footer: siteFooter(context),
      most: two ? 1080 : 680,
      children: [
        const UpdateNotice(),
        if (two)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [spending, const SizedBox(height: 18), personal, const SizedBox(height: 24), const HomeTip(), quote],
                ),
              ),
              const SizedBox(width: 32),
              Expanded(
                child: Transform.translate(
                  offset: const Offset(0, -14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [title, rows]),
                ),
              ),
            ],
          )
        else ...[
          spending,
          const SizedBox(height: 18),
          personal,
          if (isWide(context)) ...[
            title,
            rows,
          ] else
            FadeToWhite(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [title, rows]),
            ),
          const SizedBox(height: 24),
          const HomeTip(),
          quote,
        ],
      ],
    );
  }
}
