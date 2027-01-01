import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../ledger.dart';
import '../look.dart';
import '../money.dart';
import '../renewals.dart';
import 'common.dart';
import 'sign_in.dart';

class SubscriptionsScreen extends StatelessWidget {
  const SubscriptionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final all = Scope.of(context).subscriptions, today = Scope.today(context);
    return AppPage(
      title: 'Subscriptions',
      bottom: PillButton(label: 'Add subscription', icon: 'plus', kind: PillKind.glass, big: true, onTap: () => _edit(context)),
      children: [
        GlassCard(
          main: true,
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Every month', style: type(18.5, weight: 600)),
              BigAmount(rupees(all.fold(0, (a, s) => a + s.paise))),
              Text('Added to your spending on each date', style: type(15.5, color: onCard(muted))),
            ],
          ),
        ),
        const SectionTitle('Payments'),
        if (all.isEmpty)
          const EmptyNote('Add a phone recharge, rent or anything you pay monthly.')
        else
          SolidList(
            children: [
              for (final s in all)
                SwipeToEdit(
                  onEdit: () => _edit(context, s),
                  child: RowTile(
                    leading: const AppIcon('loop'),
                    title: s.name,
                    sub: 'Next on ${dayLabel(s.next, today: today)}',
                    amount: rupees(s.paise),
                    onTap: () => _edit(context, s),
                  ),
                ),
            ],
          ),
        if (!Scope.deviceOf(context).inBrowser) ...[const SectionTitle('Reminders'), const _Reminders()],
      ],
    );
  }
}

/// How long before a payment this phone tells about it, and at what time.
class _Reminders extends StatelessWidget {
  const _Reminders();

  static Future<void> _change(BuildContext context, Remind r) async {
    final device = Scope.deviceOf(context);
    // Android's own question comes in front of the app.
    if (remind.value.days == 0 && r.days > 0 && !await Scope.lockOf(context).visit(device.mayNotify)) {
      if (context.mounted) toast(context, 'Allow notifications for Rupolog in your phone’s settings first');
      return;
    }
    remind.value = r;
    await device.writeRemind(r);
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: remind,
    builder: (context, now, _) {
      final time = TimeOfDay(hour: now.minutes ~/ 60, minute: now.minutes % 60);
      return SolidList(
        children: [
          Column(
            children: [
              const RowTile(leading: AppIcon('loop'), title: 'Remind me before renewals', sub: 'A notification on this phone'),
              Choices(
                const {0: 'Off', 1: '1 day', 3: '3 days', 7: '7 days'},
                now: now.days,
                onTap: (days) => _change(context, (days: days, minutes: now.minutes)),
              ),
            ],
          ),
          if (now.days > 0)
            RowTile(
              leading: const AppIcon('hist'),
              title: 'Time',
              sub: time.format(context),
              end: AppIcon('right', size: 20, color: navy, stroke: 2),
              onTap: () async {
                final t = await showTimePicker(context: context, initialTime: time);
                if (t != null && context.mounted) await _change(context, (days: now.days, minutes: t.hour * 60 + t.minute));
              },
            ),
        ],
      );
    },
  );
}

Future<void> _edit(BuildContext context, [Subscription? old]) {
  final data = Scope.read(context);
  final name = TextEditingController(text: old?.name), amount = TextEditingController(text: old == null ? '' : plain(old.paise));
  var next = old?.next ?? Scope.today(context), category = old?.category ?? 'Bills';
  String? nameError, amountError, dateError;
  return showSheet<void>(
    context,
    title: old?.name ?? 'Add subscription',
    children: (context, setState) {
      final today = Scope.today(context);
      Future<void> pickDate() async {
        final first = DateTime.parse(today), now = DateTime.parse(next);
        final d = await showDatePicker(context: context, initialDate: now.isBefore(first) ? first : now, firstDate: first, lastDate: DateTime(first.year + 5));
        if (d != null && context.mounted) {
          setState(() {
            next = isoDate(d);
            dateError = null;
          });
        }
      }

      Future<void> save() async {
        final n = name.text.trim(), p = parsePaise(amount.text), now = Scope.today(context);
        setState(() {
          nameError = n.isEmpty ? 'Enter a name.' : null;
          amountError = p == null ? 'Enter an amount above ₹0.' : null;
          dateError = next.compareTo(now) < 0 ? 'Choose today or a later date.' : null;
        });
        if (n.isEmpty || p == null || dateError != null) return;
        if (!await signedIn(context) || !context.mounted) return;
        final s = Subscription(
          id: old?.id ?? data.newId(),
          name: n,
          paise: p,
          next: next,
          day: next == old?.next ? old!.day : int.parse(next.substring(8)),
          category: category,
        );
        final adds = next == now && !data.txs.any((t) => t.id == '${s.id}_$now');
        data.saveSubscription(s);
        toast(
          context,
          adds ? 'Saved, and added for today' : 'Saved',
          undo: () => data.putBack(subscription: old, withoutSubscription: old == null ? s.id : null, without: [if (adds) '${s.id}_$now']),
        );
        Navigator.pop(context);
      }

      final arrow = AppIcon('right', size: 20, color: navy, stroke: 2);
      return [
        LabeledField(
          label: 'Name',
          hint: 'Phone recharge',
          controller: name,
          warning: nameError,
          onChanged: (_) => nameError == null ? null : setState(() => nameError = null),
        ),
        LabeledField(
          label: 'Amount each month in rupees',
          hint: '0',
          controller: amount,
          keyboard: const TextInputType.numberWithOptions(decimal: true),
          warning: amountError,
          formatters: <TextInputFormatter>[AmountFormatter((m) => m == amountError ? null : setState(() => amountError = m))],
        ),
        const SizedBox(height: 16),
        SolidList(
          children: [
            RowTile(
              leading: const AppIcon('hist'),
              title: dayLabel(next, today: today),
              sub: 'Next payment date',
              end: arrow,
              onTap: pickDate,
            ),
            RowTile(
              leading: const AppIcon('tag'),
              title: category,
              sub: 'Category',
              end: arrow,
              onTap: () async {
                final c = await pickCategory(context, category);
                if (c != null && context.mounted) setState(() => category = c);
              },
            ),
          ],
        ),
        if (dateError != null) FieldWarning(dateError!),
        const SizedBox(height: 18),
        PillButton(label: old == null ? 'Add subscription' : 'Save changes', onTap: save),
        if (old != null) ...[
          const SizedBox(height: 10),
          PillButton(
            label: 'Remove',
            kind: PillKind.plain,
            onTap: () {
              data.deleteSubscription(old.id);
              toast(context, 'Removed', undo: () => data.putBack(subscription: old));
              Navigator.pop(context);
            },
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Removing it keeps what was already added.', style: type(14.5, color: muted)),
          ),
        ],
        const SizedBox(height: 10),
        PillButton(label: 'Cancel', kind: PillKind.plain, onTap: () => Navigator.pop(context)),
      ];
    },
  );
}
