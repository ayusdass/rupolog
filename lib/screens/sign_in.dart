import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../look.dart';
import '../session.dart';
import '../store.dart';
import 'about.dart';
import 'common.dart';

/// Whether there is an account to save to. Asks a guest to sign in, over
/// whatever is open, and then waits for the records already in the account.
Future<bool> signedIn(BuildContext context, {bool saving = true}) async {
  final data = Scope.read(context);
  if (!data.guest) return true;
  final accounts = Scope.sessionOf(context).accounts, web = Scope.deviceOf(context).inBrowser;
  final ok = await showSheet<bool>(
    context,
    title: saving ? 'Sign in to save this' : 'Sign in',
    text: saving
        ? 'What you typed stays here. After signing in it is saved to your account, and you get it back on any phone.'
        : 'Your records come back on this device.',
    children: (context, _) => [_SignIn(accounts, web)],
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
  const _SignIn(this.accounts, this.web);
  final Accounts accounts;
  final bool web;

  @override
  State<_SignIn> createState() => _SignInState();
}

class _SignInState extends State<_SignIn> {
  var _busy = false;
  String? _problem;

  /// A phone is nearly always one person's. A computer may not be, so there it
  /// has to be said.
  late var _own = !widget.web || defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    // Before the tap: a browser may block Google's window if anything is waited
    // for after it.
    widget.accounts.ownDevice(_own);
  }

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
        if (widget.web)
          SwitchRow(
            label: 'This is my own device',
            sub: _own ? 'You stay signed in, with a copy of your records in this browser.' : 'Closing this page signs you out and leaves nothing here.',
            on: _own,
            onTap: () {
              setState(() => _own = !_own);
              widget.accounts.ownDevice(_own);
            },
          ),
        const SizedBox(height: 8),
        if (_busy)
          const Center(
            child: SizedBox.square(
              dimension: 58,
              child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator()),
            ),
          )
        else if (names.isEmpty)
          GoogleButton(onTap: _signIn)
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
          'By continuing you agree to the terms, and that your records are kept as the privacy policy says.',
          textAlign: TextAlign.center,
          style: type(14, color: muted, height: 1.4),
        ),
        Wrap(alignment: WrapAlignment.center, children: [_Link('Privacy policy', const PrivacyScreen()), _Link('Terms', const TermsScreen())]),
        Text(
          'Only you see your records in this app. The person who set it up could technically see them in its database.',
          textAlign: TextAlign.center,
          style: type(14, color: muted, height: 1.4),
        ),
      ],
    );
  }
}

class _Link extends StatelessWidget {
  const _Link(this.label, this.page);
  final String label;
  final Widget page;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: () => openPage<void>(context, page),
    child: Container(
      constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      alignment: Alignment.center,
      width: label.length * 9 + 28,
      child: Text(label, style: type(15, weight: 600, color: tealInk)),
    ),
  );
}

/// Google asks for its logo in its own colours, on white, with these greys.
class GoogleButton extends StatelessWidget {
  const GoogleButton({super.key, required this.onTap});
  final VoidCallback onTap;

  static const _logo =
      '<svg viewBox="0 0 48 48">'
      '<path fill="#EA4335" d="M24 9.5c3.54 0 6.71 1.22 9.21 3.6l6.85-6.85C35.9 2.38 30.47 0 24 0 14.62 0 6.51 5.38 2.56 13.22l7.98 6.19C12.43 13.72 17.74 9.5 24 9.5z"/>'
      '<path fill="#4285F4" d="M46.98 24.55c0-1.57-.15-3.09-.38-4.55H24v9.02h12.94c-.58 2.96-2.26 5.48-4.78 7.18l7.73 6c4.51-4.18 7.09-10.36 7.09-17.65z"/>'
      '<path fill="#FBBC05" d="M10.53 28.59c-.48-1.45-.76-2.99-.76-4.59s.27-3.14.76-4.59l-7.98-6.19C.92 16.46 0 20.12 0 24c0 3.88.92 7.54 2.56 10.78l7.97-6.19z"/>'
      '<path fill="#34A853" d="M24 48c6.48 0 11.93-2.13 15.89-5.81l-7.73-6c-2.15 1.45-4.92 2.3-8.16 2.3-6.26 0-11.57-4.22-13.47-9.91l-7.98 6.19C6.51 42.62 14.62 48 24 48z"/>'
      '</svg>';

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    radius: 30,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: const Color(0xFF747775)),
      boxShadow: const [BoxShadow(color: Color(0x1F4B9AA8), blurRadius: 16, offset: Offset(0, 6))],
    ),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 58),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SvgPicture.string(_logo, width: 23, height: 23, excludeFromSemantics: true),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                'Continue with Google',
                textAlign: TextAlign.center,
                style: type(18, weight: 600, color: const Color(0xFF1F1F1F)),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
