import 'package:material_ui/material_ui.dart';

import '../look.dart';
import '../session.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen(this.accounts, {super.key});
  final Accounts accounts;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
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
    setState(() {
      _busy = false;
      _problem = switch (result) {
        SignInResult.ok => null,
        // Google also reports a wrong setup as cancelled, so do not blame the user.
        SignInResult.cancelled => 'You are not signed in yet.',
        SignInResult.offline => 'No internet. Signing in the first time needs a connection.',
        SignInResult.blocked => 'Your browser stopped Google’s window. Allow pop-ups for this page, then try again.',
        SignInResult.failed || SignInResult.otherAccount => 'Signing in did not work. Check your internet and try again.',
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final names = widget.accounts.testNames;
    return Backdrop(
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: Colors.white, width: 2),
                        boxShadow: const [BoxShadow(color: Color(0x403F9AA5), blurRadius: 24, offset: Offset(0, 10))],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(26),
                        child: Image.asset('assets/logo.png', width: 104, height: 104, excludeFromSemantics: true),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Semantics(
                    header: true,
                    child: Text('Rupolog', textAlign: TextAlign.center, style: type(34, weight: 700, tight: -.03)),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Your spending, and who owes whom.',
                    textAlign: TextAlign.center,
                    style: type(17, color: muted),
                  ),
                  const SizedBox(height: 28),
                  if (_busy)
                    const Center(child: SizedBox.square(dimension: 48, child: CircularProgressIndicator()))
                  else if (names.isEmpty)
                    PillButton(label: 'Continue with Google', big: true, onTap: _signIn)
                  else
                    for (final n in names)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: PillButton(label: 'Continue as $n (test)', big: true, onTap: () => _signIn(n)),
                      ),
                  if (_problem != null) FieldWarning(_problem!),
                  const SizedBox(height: 22),
                  Text(
                    'Only you see your records in this app. The person who set it up could technically see them in its database.',
                    textAlign: TextAlign.center,
                    style: type(14.5, color: muted, height: 1.4),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
