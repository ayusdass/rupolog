import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'device.dart';
import 'lock.dart';
import 'look.dart';
import 'screens/sign_in.dart';
import 'session.dart';
import 'store.dart';

/// Shows the sign-in screen or one account's records, never two accounts'.
class Root extends StatefulWidget {
  const Root({super.key, required this.accounts, required this.open, required this.today, required this.device, required this.lock});
  final Accounts accounts;
  final AppData Function(Account) open;
  final String Function() today;
  final Device device;
  final AppLock lock;

  @override
  State<Root> createState() => _RootState();
}

class _RootState extends State<Root> {
  late final StreamSubscription<Account?> _changes;
  var _known = false;
  Account? _account;
  AppData? _data;

  @override
  void initState() {
    super.initState();
    _changes = widget.accounts.current.listen(_changed);
  }

  void _changed(Account? account) {
    if (_known && account?.uid == _account?.uid) return;
    final old = _data;
    setState(() {
      _known = true;
      _account = account;
      _data = account == null ? null : widget.open(account);
    });
    // The screens still listen to it until they are gone.
    if (old != null) WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  Future<void> _signOut() async {
    final account = _account, old = _data;
    if (account == null || old == null) return;
    setState(() => _data = null);
    await WidgetsBinding.instance.endOfFrame;
    old.dispose();
    try {
      await widget.accounts.signOut();
    } catch (e) {
      debugPrint('Sign-out failed: ${e.runtimeType}');
      if (mounted && _account == account) setState(() => _data = widget.open(account));
    }
  }

  @override
  void dispose() {
    _changes.cancel();
    _data?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final account = _account, data = _data;
    if (account != null && data != null) {
      return ExpenseApp(
        key: ValueKey(account.uid),
        session: Session(account: account, accounts: widget.accounts, signOut: _signOut),
        data: data,
        today: widget.today,
        device: widget.device,
        lock: widget.lock,
      );
    }
    return MaterialApp(
      title: 'Expense Tracker',
      debugShowCheckedModeBanner: false,
      theme: appTheme(),
      home: Scaffold(
        body: _known && account == null ? SignInScreen(widget.accounts) : const Backdrop(child: Center(child: CircularProgressIndicator())),
      ),
    );
  }
}
