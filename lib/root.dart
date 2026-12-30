import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'device.dart';
import 'lock.dart';
import 'look.dart';
import 'session.dart';
import 'store.dart';

/// Shows the app, empty until someone signs in, and never two accounts'
/// records.
class Root extends StatefulWidget {
  const Root({super.key, required this.accounts, required this.open, required this.today, required this.device, required this.lock, this.deleted = false});
  final Accounts accounts;

  /// The records of an account, or none for nobody.
  final AppData Function(Account?) open;
  final String Function() today;
  final Device device;
  final AppLock lock;

  /// Whether an account was deleted just before the page was loaded again.
  final bool deleted;

  @override
  State<Root> createState() => _RootState();
}

class _RootState extends State<Root> {
  late final StreamSubscription<Account?> _changes;
  var _known = false;
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  Account? _account;
  AppData? _data;

  @override
  void initState() {
    super.initState();
    _changes = widget.accounts.current.listen(_changed);
    if (widget.deleted) WidgetsBinding.instance.addPostFrameCallback((_) => showToast(_messenger.currentState!, _deleted));
  }

  void _changed(Account? account) {
    if (_known && account?.uid == _account?.uid) return;
    final old = _data;
    if (account != null && old != null && old.guest) {
      setState(() => _account = account);
      return old.join(account.uid); // what is being typed stays open
    }
    setState(() {
      _known = true;
      _account = account;
      _data = widget.open(account);
    });
    // The next to sign in may be someone else, perhaps much later.
    if (account == null) widget.lock.relock();
    // The screens still listen to it until they are gone.
    if (old != null) WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  /// Closes the records, then leaves the account in the given way.
  Future<void> _leave(Future<void> Function() how, {required Duration within, required String failed, String? done}) async {
    final account = _account, old = _data;
    if (account == null || old == null) return;
    setState(() => _data = null);
    await WidgetsBinding.instance.endOfFrame;
    old.dispose();
    var message = done;
    try {
      await how().timeout(within);
    } catch (e) {
      debugPrint('Leaving failed: ${e.runtimeType}');
      message = failed;
      if (mounted && _account == account) setState(() => _data = widget.open(account));
    }
    await WidgetsBinding.instance.endOfFrame;
    if (_messenger.currentState case final m? when message != null) showToast(m, message);
  }

  Future<void> _signOut() => _leave(widget.accounts.signOut, within: const Duration(seconds: 20), failed: 'Signing out did not work. Please try again.');

  static const _deleted = 'Your account and all its records are deleted.';
  Future<void> _delete() => _leave(
    widget.accounts.delete,
    within: const Duration(seconds: 90),
    failed: 'Not everything could be deleted. Check your internet and try again.',
    done: _deleted,
  );

  @override
  void dispose() {
    _changes.cancel();
    _data?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    if (data != null) {
      return ExpenseApp(
        key: ObjectKey(data),
        messenger: _messenger,
        session: Session(account: _account, accounts: widget.accounts, signOut: _signOut, delete: _delete),
        data: data,
        today: widget.today,
        device: widget.device,
        lock: widget.lock,
      );
    }
    return MaterialApp(
      title: 'Rupolog',
      scaffoldMessengerKey: _messenger,
      debugShowCheckedModeBanner: false,
      theme: appTheme(),
      home: const Scaffold(
        body: Backdrop(child: Center(child: CircularProgressIndicator())),
      ),
    );
  }
}
