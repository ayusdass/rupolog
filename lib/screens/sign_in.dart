import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../look.dart';
import '../session.dart';
import '../store.dart';

/// Whether there is an account to save to. Asks a guest to sign in, over
/// whatever is open, and then waits for the records already in the account.
Future<bool> signedIn(BuildContext context, {bool saving = true}) async {
  final data = Scope.read(context);
  if (!data.guest) return true;
  final accounts = Scope.sessionOf(context).accounts;
  final ok = await showSheet<bool>(
    context,
    title: saving ? 'Sign in to save this' : 'Sign in',
    text: saving
        ? 'What you typed stays here. After signing in it is saved to your account, and you get it back on any phone.'
        : 'Your records come back on this device.',
    children: (context, _) => [_SignIn(accounts)],
  );
  if (ok != true) return false;
  final here = await _arrived(data);
  if (!here && context.mounted) toast(context, 'You are signed in, but your records have not arrived yet. Please try again.');
  return here && context.mounted;
}

/// Saving checks what is already there, such as a loan being repaid.
Future<bool> _arrived(AppData data) async {
  final done = Completer<bool>();
  void look() {
    if (!done.isCompleted && !data.guest && data.confirmed) done.complete(true);
  }

  data.addListener(look);
  look();
  try {
    return await done.future.timeout(const Duration(seconds: 15), onTimeout: () => false);
  } finally {
    data.removeListener(look);
  }
}

class _SignIn extends StatefulWidget {
  const _SignIn(this.accounts);
  final Accounts accounts;

  @override
  State<_SignIn> createState() => _SignInState();
}

class _SignInState extends State<_SignIn> {
  var _busy = false;
  String? _problem;

  Future<void> _signIn([String? testName]) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    final result = await widget.accounts.signIn(testName);
    if (!mounted) return;
    if (result == SignInResult.ok) return Navigator.pop(context, true);
    setState(() {
      _busy = false;
      _problem = switch (result) {
        // Google also reports a wrong setup as cancelled, so do not blame the user.
        SignInResult.cancelled => 'You are not signed in yet.',
        SignInResult.offline => 'No internet. Signing in the first time needs a connection.',
        SignInResult.blocked => 'Your browser stopped Google’s window. Allow pop-ups for this page, then try again.',
        _ => 'Signing in did not work. Check your internet and try again.',
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final names = widget.accounts.testNames;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        if (_busy)
          const Center(
            child: SizedBox.square(
              dimension: 58,
              child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator()),
            ),
          )
        else if (names.isEmpty)
          PillButton(label: 'Continue with Google', big: true, onTap: _signIn)
        else
          for (final n in names)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: PillButton(label: 'Continue as $n (test)', big: true, onTap: () => _signIn(n)),
            ),
        if (_problem != null) FieldWarning(_problem!),
        const SizedBox(height: 10),
        PillButton(label: 'Not now', kind: PillKind.plain, onTap: () => Navigator.pop(context, false)),
        const SizedBox(height: 14),
        Text(
          'Only you see your records in this app. The person who set it up could technically see them in its database.',
          textAlign: TextAlign.center,
          style: type(14, color: muted, height: 1.4),
        ),
      ],
    );
  }
}
