import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../ledger.dart';
import '../look.dart';
import '../money.dart';
import 'common.dart';
import 'people.dart';

/// Who shared a bill, by person ID, and who paid it. A null payer is the user.
typedef BillSplit = ({List<String> friends, String? payer});
const BillSplit noSplit = (friends: [], payer: null);

/// Priya, Rahul and Kabir
String joinNames(Iterable<String> names) {
  final l = names.toList();
  return l.length < 2 ? l.join() : '${l.take(l.length - 1).join(', ')} and ${l.last}';
}

/// Returns the new choice, or null when dismissed.
Future<BillSplit?> editSplit(BuildContext context, {required int? paise, required BillSplit current}) {
  final friends = {...current.friends};
  var payer = current.payer;
  return showSheet<BillSplit>(
    context,
    title: 'Split with friends',
    text: paise == null ? 'You can enter the amount after this.' : '${rupees(paise)} shared equally, you included.',
    children: (context, setState) {
      final people = Scope.of(context).people.where((p) => !p.archived || friends.contains(p.id)).toList();
      final chosen = people.where((p) => friends.contains(p.id)).toList(), who = chosen.where((p) => p.id == payer).firstOrNull;
      final share = equalShares(paise ?? 0, friends.length + 1), names = joinNames(chosen.map((p) => p.name));
      return [
        for (final p in people)
          OptionRow(
            label: p.name,
            leading: Avatar(p.name),
            sub: twinNote(people, p),
            onlyOne: false,
            selected: friends.contains(p.id),
            onTap: () => setState(() {
              if (!friends.remove(p.id)) friends.add(p.id);
              if (!friends.contains(payer)) payer = null;
            }),
          ),
        const SizedBox(height: 10),
        PillButton(
          label: 'Add someone new',
          icon: 'plus',
          kind: PillKind.plain,
          onTap: () async {
            final added = await editPerson(context);
            if (added != null && context.mounted) setState(() => friends.add(added.id));
          },
        ),
        if (friends.isNotEmpty) ...[
          const SectionTitle('Who paid?'),
          OptionRow(label: 'You', selected: payer == null, onTap: () => setState(() => payer = null)),
          for (final p in chosen) OptionRow(label: p.name, sub: twinNote(people, p), selected: p.id == payer, onTap: () => setState(() => payer = p.id)),
          if (paise != null)
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: dark ? mist : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: teal, width: 1.5),
              ),
              child: Text(
                'Your share is ${rupees(who == null ? share.payer : share.each)}, and only that counts as spending. '
                '${who == null ? '$names${chosen.length > 1 ? ' each owe' : ' owes'} you' : 'You owe ${who.name}'} ${rupees(share.each)}.',
                style: type(16, height: 1.4),
              ),
            ),
        ],
        const SizedBox(height: 16),
        PillButton(label: 'Done', onTap: () => Navigator.pop(context, (friends: friends.toList(), payer: payer))),
        if (friends.isNotEmpty) ...[
          const SizedBox(height: 10),
          PillButton(label: 'Do not split', kind: PillKind.plain, onTap: () => Navigator.pop(context, noSplit)),
        ],
      ];
    },
  );
}
