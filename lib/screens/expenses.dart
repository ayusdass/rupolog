import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../ledger.dart';
import '../look.dart';
import '../money.dart';
import 'common.dart';
import 'sign_in.dart';
import 'entry_form.dart';
import 'subscriptions.dart';

class ExpensesScreen extends StatelessWidget {
  const ExpensesScreen({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: Scope.monthOf(context),
    builder: (context, month, _) {
      final data = Scope.of(context), txs = newestFirst(data.txs.where((t) => t.type == TxType.personal && t.date.startsWith(month)));
      final groups = byCategory(txs, month), total = spentIn(txs, month), monthly = data.subscriptions.fold(0, (a, s) => a + s.paise);
      final arrow = AppIcon('right', size: 20, color: navy, stroke: 2);
      return AppPage(
        title: 'Personal',
        bottom: PillButton(label: 'Add purchase', icon: 'plus', kind: PillKind.glass, big: true, onTap: () => openEntry(context)),
        children: [
          const SpendingCard(size: 55),
          const SizedBox(height: 16),
          SolidList(
            children: [
              RowTile(
                leading: const AppIcon('goal'),
                title: 'Monthly budget',
                sub: data.budget == 0 ? 'Not set' : rupees(data.budget),
                end: arrow,
                onTap: () => _editBudget(context),
              ),
              RowTile(
                leading: const AppIcon('loop'),
                title: 'Subscriptions',
                sub: monthly == 0 ? 'Payments that repeat every month' : '${rupees(monthly)} a month',
                end: arrow,
                onTap: () => openPage(context, const SubscriptionsScreen()),
              ),
            ],
          ),
          if (groups.isNotEmpty) ...[
            const SectionTitle('By category'),
            SolidList(
              children: [for (final g in groups) CategoryBar(name: g.category, paise: g.paise, most: groups.first.paise, total: total)],
            ),
          ],
          const SectionTitle('History'),
          if (txs.isEmpty) const EmptyNote('No purchases in this month.') else SolidList(inset: 60, children: [for (final t in txs) TxRow(t)]),
        ],
      );
    },
  );
}

/// One category's spending, with a bar against the largest.
class CategoryBar extends StatelessWidget {
  const CategoryBar({super.key, required this.name, required this.paise, required this.most, required this.total});
  final String name;
  final int paise, most, total;

  @override
  Widget build(BuildContext context) {
    final percent = (paise * 100 / total).round();
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(name, style: type(17, weight: 600))),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .4),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(shown(context, rupees(paise)), style: type(17, weight: 600)),
                  ),
                ),
                const SizedBox(width: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 38),
                  child: Text(
                    percent == 0 ? '<1%' : '$percent%',
                    textAlign: TextAlign.right,
                    style: type(14.5, color: muted),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            FractionallySizedBox(
              widthFactor: paise / most,
              alignment: Alignment.centerLeft,
              child: Container(
                height: 10,
                constraints: const BoxConstraints(minWidth: 3),
                decoration: BoxDecoration(
                  color: teal, // under the gradient, when there is one
                  gradient: dark ? const LinearGradient(colors: [Color(0xFF15806F), Color(0xFF35AE9A)]) : null,
                  borderRadius: BorderRadius.horizontal(right: Radius.circular(4)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _editBudget(BuildContext context) {
  final data = Scope.read(context), amount = TextEditingController(text: data.budget == 0 ? '' : plain(data.budget));
  const step = 500.0, most = 50000.0;
  String? warning;
  return showSheet<void>(
    context,
    title: 'Monthly budget',
    text: 'You get a warning at 80%, and again if you go over. Loans are not counted.',
    children: (context, setState) => [
      LabeledField(
        label: 'Most you want to spend in a month',
        hint: '0',
        controller: amount,
        keyboard: const TextInputType.numberWithOptions(decimal: true),
        warning: warning,
        formatters: <TextInputFormatter>[AmountFormatter((m) => m == warning ? null : setState(() => warning = m))],
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 8),
      SliderTheme(
        data: SliderThemeData(trackHeight: 8, thumbShape: const GlassKnob(), tickMarkShape: SliderTickMarkShape.noTickMark),
        child: Slider(
          max: most,
          divisions: most ~/ step,
          activeColor: teal,
          inactiveColor: dark ? const Color(0xFF3A403E) : const Color(0xFFBFE9E4),
          // Moves in steps, but typing any amount still works.
          value: (((parsePaise(amount.text) ?? 0) / 100 / step).round() * step).clamp(0, most),
          semanticFormatterCallback: (v) => rupees(v.round() * 100),
          onChanged: (v) => setState(() {
            amount.text = v == 0 ? '' : '${v.round()}';
            warning = null;
          }),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('₹0', style: type(14, color: muted)),
            Text(rupees(most.round() * 100), style: type(14, color: muted)),
          ],
        ),
      ),
      const SizedBox(height: 18),
      PillButton(
        label: 'Save budget',
        onTap: () async {
          final paise = parsePaise(amount.text);
          if (paise == null) return setState(() => warning = 'Enter a budget above ₹0.');
          if (!await signedIn(context) || !context.mounted) return;
          data.saveBudget(paise);
          Navigator.pop(context);
        },
      ),
      if (data.budget > 0) ...[
        const SizedBox(height: 10),
        PillButton(
          label: 'Remove budget',
          kind: PillKind.plain,
          onTap: () {
            data.saveBudget(0);
            Navigator.pop(context);
          },
        ),
      ],
      const SizedBox(height: 10),
      PillButton(label: 'Cancel', kind: PillKind.plain, onTap: () => Navigator.pop(context)),
    ],
  );
}
