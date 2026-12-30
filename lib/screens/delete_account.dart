import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../ledger.dart';
import '../look.dart';
import '../money.dart';
import '../session.dart';

/// Makes sure the user means it: says what is lost, asks for a typed word,
/// asks once more, and then checks who is there.
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});
  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  final _word = TextEditingController();
  var _busy = false;
  String? _problem;

  bool get _meant => _word.text.trim().toUpperCase() == 'DELETE';

  @override
  void dispose() {
    _word.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (_busy || !_meant) return;
    final session = Scope.sessionOf(context), lock = Scope.lockOf(context);
    final sure = await confirm(
      context,
      title: 'Last chance',
      text: 'After this, nobody can bring your records back. Google will ask you to choose ${session.account!.email} once more.',
      yes: 'Delete everything for ever',
      no: 'Keep my account',
      danger: true,
    );
    if (!sure || !mounted) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    final who = await lock.visit(session.accounts.confirm);
    if (!mounted) return;
    if (who == SignInResult.ok) return session.delete();
    setState(() {
      _busy = false;
      _problem = switch (who) {
        SignInResult.offline => 'No internet. Nothing was deleted.',
        SignInResult.otherAccount => 'That was a different Google account. Nothing was deleted.',
        _ => 'Google did not confirm it is you. Nothing was deleted.',
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = Scope.of(context), email = Scope.sessionOf(context).account!.email, owed = totals(data.txs);
    String count(int n, String one, String many) => '$n ${n == 1 ? one : many}';
    final lost = [
      count(data.txs.length, 'transaction', 'transactions'),
      '${count(data.people.length, 'person', 'people')}, with everything you gave and took',
      count(data.wishes.length, 'wishlist item', 'wishlist items'),
      count(data.subscriptions.length, 'subscription', 'subscriptions'),
      'Your budget, UPI ID and profile picture',
      'Your Rupolog account, on every device',
    ];
    return AppPage(
      title: 'Delete account',
      bottom: PillButton(
        label: _busy ? 'Checking it is you…' : 'Delete my account',
        kind: PillKind.danger,
        big: true,
        onTap: _meant && !_busy ? _delete : null,
      ),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF5F4),
            borderRadius: BorderRadius.circular(cardRadius),
            border: Border.all(color: red, width: 2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const AppIcon('warn', size: 30, color: red, stroke: 2),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text('This cannot be undone', style: type(21, weight: 700, color: red, height: 1.2)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text('Everything saved for $email will be erased for ever:', style: type(16.5, weight: 600, height: 1.4)),
              for (final l in lost)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('•  ', style: type(16.5, weight: 700, color: red)),
                      Expanded(child: Text(l, style: type(16.5, height: 1.35))),
                    ],
                  ),
                ),
              if (owed.receive > 0 || owed.pay < 0) ...[
                const SizedBox(height: 14),
                Text(
                  [
                    if (owed.receive > 0) 'People still owe you ${rupees(owed.receive)}.',
                    if (owed.pay < 0) 'You still owe ${rupees(-owed.pay)}.',
                    'You will have no record of it.',
                  ].join(' '),
                  style: type(16.5, weight: 700, color: red, height: 1.4),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            'Your Google account itself is not touched. If you only want to leave this device, sign out instead.',
            style: type(15.5, color: muted, height: 1.4),
          ),
        ),
        LabeledField(
          label: 'Type DELETE to go on',
          hint: 'DELETE',
          controller: _word,
          maxLength: 12,
          warning: _problem,
          onChanged: (_) => setState(() => _problem = null),
        ),
      ],
    );
  }
}
