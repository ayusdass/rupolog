import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../ledger.dart';
import '../look.dart';
import '../money.dart';
import 'common.dart';
import 'footer.dart';
import 'sign_in.dart';
import 'entry_form.dart';
import 'remind.dart';

class PeopleScreen extends StatelessWidget {
  const PeopleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final people = Scope.of(context).people;
    final shown = people.where((p) => !p.archived), archived = people.where((p) => p.archived);
    return AppPage(
      title: 'People',
      back: false,
      wave: false,
      bottomSpace: tabSpace(context),
      footer: siteFooter(context),
      trailing: IconAction('addp', label: 'Add person', size: 31, onTap: () => editPerson(context)),
      children: [
        if (shown.isEmpty) const EmptyNote('Add someone you give money to or take money from.') else SolidList(children: [for (final p in shown) PersonRow(p)]),
        if (archived.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
            child: Text('Archived', style: type(16, weight: 600, color: muted)),
          ),
          SolidList(children: [for (final p in archived) PersonRow(p)]),
        ],
      ],
    );
  }
}

/// Not on a computer, also when the website is open there.
bool get _canCall => defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;

/// Opens the phone's dialer with the number filled in. The user calls from there.
Future<void> _call(BuildContext context, String number) async {
  final ok = await Scope.deviceOf(context).openLink('tel:${number.replaceAll(RegExp(r'[^\d+]'), '')}');
  if (!ok && context.mounted) toast(context, 'No phone app opened. The number is $number.');
}

class PersonScreen extends StatelessWidget {
  const PersonScreen(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context) {
    final data = Scope.of(context), person = data.person(id);
    if (person == null) return const AppPage(title: 'Contact', children: []);
    final balance = balanceOf(data.txs, id), txs = newestFirst(data.txs.where((t) => t.personId == id)), name = person.name;
    return AppPage(
      title: name,
      trailing: IconAction(
        'pen',
        label: 'Edit contact',
        onTap: () async {
          final saved = await editPerson(context, existing: person);
          if (!person.archived && (saved?.archived ?? false) && context.mounted) Navigator.pop(context);
        },
      ),
      bottom: person.archived
          ? PillButton(
              label: 'Restore from archive',
              kind: PillKind.glass,
              big: true,
              onTap: () => data.savePerson(Person(id: id, name: name, phone: person.phone)),
            )
          : PillButton(
              label: 'Add transaction',
              icon: 'plus',
              kind: PillKind.glass,
              big: true,
              onTap: () => addEntry(context, personId: id),
            ),
      children: [
        GlassCard(
          main: true,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 26),
          child: Row(
            children: [
              Avatar(name, size: 72),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      balance > 0
                          ? '$name owes you'
                          : balance < 0
                          ? 'You owe $name'
                          : 'Settled',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: type(18.5, weight: 600),
                    ),
                    BigAmount(signed(balance)),
                    if (person.phone.isNotEmpty) Text(person.phone, style: type(15, color: onCard(muted), height: 1.35)),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              flex: 13,
              child: PillButton(
                label: 'Record payment',
                onTap: balance == 0 ? null : () => openEntry(context, type: balance > 0 ? TxType.repaymentReceived : TxType.loanRepayment, personId: id),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 10,
              child: PillButton(label: 'Remind', kind: PillKind.plain, onTap: balance > 0 ? () => remind(context, person) : null),
            ),
          ],
        ),
        if (_canCall) ...[
          const SizedBox(height: 10),
          PillButton(
            label: 'Call',
            icon: 'call',
            kind: PillKind.glass,
            gray: person.phone.isEmpty,
            onTap: () => person.phone.isEmpty ? toast(context, 'No number added. Tap the pencil to add one.') : _call(context, person.phone),
          ),
        ],
        const SectionTitle('History'),
        if (txs.isEmpty) const EmptyNote('Nothing recorded yet.') else SolidList(inset: 60, children: [for (final t in txs) TxRow(t, inPerson: true)]),
      ],
    );
  }
}

/// Stands out from the other buttons, as it saves the most typing.
class _ContactsButton extends StatelessWidget {
  const _ContactsButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(34),
      gradient: glassTint,
      border: Border.all(color: teal, width: 1.5),
      boxShadow: glow(0x264B9AA8, 18, 7),
    ),
    child: Pressable(
      onTap: onTap,
      radius: 34,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 18, 8),
        child: Row(
          children: [
            Container(
              width: 50,
              height: 50,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
              child: const AppIcon('contacts', size: 27, color: Colors.white, stroke: 1.8),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text('Choose from phone contacts', style: type(17.5, weight: 700, color: mintTint.color)),
            ),
            AppIcon('right', size: 20, color: teal, stroke: 2.2),
          ],
        ),
      ),
    ),
  );
}

/// Adds a person, or edits [existing]. Returns what was saved, or null.
Future<Person?> editPerson(BuildContext context, {Person? existing}) {
  final data = Scope.read(context);
  final name = TextEditingController(text: existing?.name), phone = TextEditingController(text: existing?.phone);
  final settled = existing != null && balanceOf(data.txs, existing.id) == 0;
  String? nameError, phoneError;
  String? contactError;
  // Google's Contacts app loses the first pick after it is first opened.
  var cameBackEmpty = false;
  var picking = false;
  final device = Scope.deviceOf(context), lock = Scope.lockOf(context);
  return showSheet<Person>(
    context,
    title: existing == null ? 'Add person' : 'Edit contact',
    children: (context, setState) {
      Future<void> save({bool archived = false}) async {
        final n = name.text.trim();
        if (n.isEmpty) return setState(() => nameError = 'Enter a name.');
        if (!await signedIn(context) || !context.mounted) return;
        final p = Person(id: existing?.id ?? data.newId(), name: n, phone: phone.text.trim(), archived: archived);
        data.savePerson(p);
        Navigator.pop(context, p);
      }

      Future<void> fromPhone() async {
        if (picking) return;
        picking = true;
        ({String name, String phone})? c;
        String? trouble;
        try {
          c = await lock.visit(device.pickContact);
        } catch (_) {
          trouble = 'That contact could not be read. Type the name instead.';
        }
        picking = false;
        if (!context.mounted) return;
        setState(() {
          contactError = trouble;
          cameBackEmpty = c == null && trouble == null;
          if (c == null) return;
          name.text = c.name.trim();
          phone.text = c.phone.replaceAll('(0)', '').replaceAll(RegExp(r'[^\d+\s-]'), '').trim();
          nameError = phoneError = null;
        });
      }

      return [
        const SizedBox(height: 10),
        if (!device.inBrowser) ...[
          _ContactsButton(onTap: fromPhone),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              cameBackEmpty ? 'No contact came back. If you picked someone, please try once more.' : 'The app sees only the person you pick.',
              style: type(14.5, weight: cameBackEmpty ? 600 : 400, color: cameBackEmpty ? navy : muted),
            ),
          ),
          if (contactError != null) FieldWarning(contactError!),
        ],
        LabeledField(label: 'Name', controller: name, warning: nameError, onChanged: (_) => nameError == null ? null : setState(() => nameError = null)),
        LabeledField(
          label: 'Phone number (optional)',
          controller: phone,
          keyboard: TextInputType.phone,
          maxLength: 20,
          warning: phoneError,
          formatters: [PhoneFormatter((m) => m == phoneError ? null : setState(() => phoneError = m))],
        ),
        const SizedBox(height: 18),
        PillButton(
          label: existing == null ? 'Add person' : 'Save',
          onTap: () => save(archived: existing?.archived ?? false),
        ),
        if (existing != null && !existing.archived) ...[
          const SizedBox(height: 10),
          PillButton(label: 'Archive', kind: PillKind.plain, onTap: settled ? () => save(archived: true) : null),
          if (!settled)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text('You can archive someone once you are settled.', style: type(14.5, color: muted)),
            ),
        ],
        const SizedBox(height: 10),
        PillButton(label: 'Cancel', kind: PillKind.plain, onTap: () => Navigator.pop(context)),
      ];
    },
  );
}

/// Lets the user choose or add a person. Returns their ID, or null.
Future<String?> pickPerson(BuildContext context, {String? current}) => showSheet<String>(
  context,
  title: 'Choose person',
  children: (context, _) => [
    for (final p in Scope.of(context).people)
      if (!p.archived || p.id == current) PersonRow(p, onTap: () => Navigator.pop(context, p.id)),
    const SizedBox(height: 12),
    PillButton(
      label: 'Add someone new',
      icon: 'plus',
      onTap: () async {
        final added = await editPerson(context);
        if (added != null && context.mounted) Navigator.pop(context, added.id);
      },
    ),
    const SizedBox(height: 10),
    PillButton(label: 'Cancel', kind: PillKind.plain, onTap: () => Navigator.pop(context)),
  ],
);
