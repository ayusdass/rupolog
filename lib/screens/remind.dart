import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../device.dart';
import '../ledger.dart';
import '../look.dart';
import '../money.dart';
import '../reminder.dart';
import 'account.dart';

/// Shows an editable reminder and hands it to WhatsApp or SMS.
Future<void> remind(BuildContext context, Person person) async {
  final data = Scope.read(context), device = Scope.deviceOf(context), today = Scope.today(context);
  final loans = openLoans(data.txs, person.id), total = balanceOf(data.txs, person.id);
  final needsNumber = internationalNumber(person.phone) == null;
  final phone = TextEditingController(text: person.phone);
  // Null is everything together; one open loan is simply that loan.
  var loan = loans.length == 1 ? loans.single : null;
  String write(String upi) => reminder(name: person.name, paise: loan?.left ?? total, date: loan?.loan.date, today: today, upi: upi);
  final message = TextEditingController(text: write(data.upi));
  String? numberError, problem;

  final opened = await showSheet<Channel>(
    context,
    title: 'Remind ${person.name}',
    children: (context, setState) {
      final upi = Scope.of(context).upi, withUpi = upi.isNotEmpty && message.text.contains(upi);
      void choose(({Tx loan, int left})? l) => setState(() {
        loan = l;
        message.text = write(withUpi ? upi : '');
      });
      Future<void> open(Channel channel) async {
        final number = internationalNumber(needsNumber ? phone.text : person.phone);
        setState(() {
          problem = null;
          final digits = phone.text.replaceAll(RegExp(r'\D'), '').length;
          numberError = number != null
              ? null
              : digits < 10
              ? 'Enter a phone number with at least 10 digits.'
              : 'Start with + and the country code for numbers outside India.';
        });
        if (number == null) return;
        if (message.text.trim().isEmpty) return setState(() => problem = 'Write a message first.');
        if (needsNumber) data.savePerson(Person(id: person.id, name: person.name, phone: phone.text.trim(), archived: person.archived));
        final ok = await device.openChat(channel, number, message.text.trim());
        if (!context.mounted) return;
        if (ok) return Navigator.pop(context, channel);
        final other = channel == Channel.sms ? Channel.whatsApp : Channel.sms;
        setState(() => problem = '${channel.label} could not be opened. Try ${other.label}, or copy the message.');
      }

      return [
        if (loans.length > 1) ...[
          OptionRow(label: 'Everything', sub: '${rupees(total)} in total', selected: loan == null, onTap: () => choose(null)),
          for (final l in loans)
            OptionRow(
              label: 'Given on ${dayLabel(l.loan.date, today: today)}',
              sub: '${rupees(l.left)} left',
              selected: l.loan.id == loan?.loan.id,
              onTap: () => choose(l),
            ),
        ],
        LabeledField(label: 'Message', controller: message, maxLength: 1000, lines: 6, onChanged: (_) => setState(() {})),
        if (upi.isEmpty)
          RowTile(
            leading: const AppIcon('upi'),
            title: 'Add my UPI ID',
            sub: 'So they know where to pay you',
            end: const AppIcon('right', size: 20, color: navy, stroke: 2),
            onTap: () async {
              final saved = await editUpi(context);
              if (context.mounted && saved != null && saved.isNotEmpty) setState(() => message.text = toggleUpi(message.text, saved));
            },
          )
        else
          SwitchRow(label: 'Include my UPI ID', sub: upi, on: withUpi, onTap: () => setState(() => message.text = toggleUpi(message.text, upi))),
        if (needsNumber)
          LabeledField(
            label: '${person.name}’s phone number',
            hint: 'Needed for WhatsApp or SMS',
            controller: phone,
            keyboard: TextInputType.phone,
            maxLength: 20,
            warning: numberError,
            formatters: [PhoneFormatter((m) => m == numberError ? null : setState(() => numberError = m))],
          ),
        if (problem != null) FieldWarning(problem!),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: PillButton(label: 'WhatsApp', onTap: () => open(Channel.whatsApp)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PillButton(label: 'SMS', onTap: () => open(Channel.sms)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        PillButton(
          label: 'Copy message',
          kind: PillKind.plain,
          onTap: () async {
            await Clipboard.setData(ClipboardData(text: message.text));
            if (!context.mounted) return;
            toast(context, 'Message copied');
            Navigator.pop(context);
          },
        ),
        const SizedBox(height: 10),
        PillButton(label: 'Cancel', kind: PillKind.plain, onTap: () => Navigator.pop(context)),
      ];
    },
  );
  if (opened != null && context.mounted) toast(context, 'Press Send in ${opened.label} when you are ready.');
}
