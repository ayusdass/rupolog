import 'package:material_ui/material_ui.dart';

import 'look.dart';
import 'screens/activity.dart';
import 'screens/entry_form.dart';
import 'screens/home.dart';
import 'screens/people.dart';
import 'screens/wishlist.dart';
import 'store.dart';

/// Gives every screen the records, today's date and the chosen month.
class Scope extends InheritedNotifier<AppData> {
  const Scope({super.key, required AppData data, required this.clock, required this.month, required super.child}) : super(notifier: data);
  final String Function() clock;
  final ValueNotifier<String> month;

  static Scope _of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<Scope>()!;
  static AppData of(BuildContext context) => _of(context).notifier!;
  static String today(BuildContext context) => _of(context).clock();
  static ValueNotifier<String> monthOf(BuildContext context) => _of(context).month;

  /// For taps, which must not subscribe the widget to changes.
  static AppData read(BuildContext context) => context.getInheritedWidgetOfExactType<Scope>()!.notifier!;
}

class ExpenseApp extends StatefulWidget {
  const ExpenseApp({super.key, required this.data, required this.today});
  final AppData data;
  final String Function() today;

  @override
  State<ExpenseApp> createState() => _ExpenseAppState();
}

class _ExpenseAppState extends State<ExpenseApp> {
  late final _month = ValueNotifier(widget.today().substring(0, 7));

  @override
  void dispose() {
    _month.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Expense Tracker',
    debugShowCheckedModeBanner: false,
    theme: appTheme(),
    builder: (context, child) => Scope(data: widget.data, clock: widget.today, month: _month, child: child!),
    home: const Shell(),
  );
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  var _tab = 0;
  void _go(int tab) => setState(() => _tab = tab);

  @override
  Widget build(BuildContext context) {
    final data = Scope.of(context);
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (left, _) {
        if (!left) _go(0);
      },
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: [
            if (!data.loaded && data.error == null)
              const Backdrop(child: Center(child: CircularProgressIndicator()))
            else
              switch (_tab) {
                0 => HomeScreen(onSeeAll: () => _go(1)),
                1 => const ActivityScreen(),
                2 => const PeopleScreen(),
                _ => const WishlistScreen(),
              },
            if (data.error != null)
              Positioned(
                left: 16,
                right: 16,
                top: MediaQuery.paddingOf(context).top,
                child: GestureDetector(onTap: data.clearError, child: const FieldWarning('Your records could not be saved or loaded just now. Tap to hide.')),
              ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 18 + MediaQuery.paddingOf(context).bottom,
              child: Dock(index: _tab, onTab: _go, onAdd: () => openEntry(context)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Room under the last row so the dock never covers it.
const dockSpace = 116.0;
