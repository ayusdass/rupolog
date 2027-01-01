import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'about.dart';
import 'device.dart';
import 'home_widgets.dart';
import 'ledger.dart';
import 'lock.dart';
import 'look.dart';
import 'renewals.dart';
import 'screens/account.dart';
import 'screens/activity.dart';
import 'screens/common.dart';
import 'screens/entry_form.dart';
import 'screens/home.dart';
import 'screens/import.dart';
import 'screens/people.dart';
import 'screens/subscriptions.dart';
import 'screens/wishlist.dart';
import 'session.dart';
import 'store.dart';

/// Gives every screen the records, today's date and the chosen month.
class Scope extends InheritedNotifier<AppData> {
  Scope({
    super.key,
    required AppData data,
    required this.clock,
    required this.month,
    required this.device,
    required this.lock,
    required this.session,
    required super.child,
  }) : _day = clock(),
       super(notifier: data);
  final String Function() clock;
  final String _day;
  final ValueNotifier<String> month;
  final Device device;
  final AppLock lock;
  final Session session;

  static Scope _of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<Scope>()!;
  static AppData of(BuildContext context) => _of(context).notifier!;
  static String today(BuildContext context) => _of(context).clock();
  static ValueNotifier<String> monthOf(BuildContext context) => _of(context).month;
  static Device deviceOf(BuildContext context) => _of(context).device;
  static AppLock lockOf(BuildContext context) => _of(context).lock;

  static Session sessionOf(BuildContext context) => _of(context).session;

  @override
  bool updateShouldNotify(Scope oldWidget) => super.updateShouldNotify(oldWidget) || _day != oldWidget._day;

  /// For taps, which must not subscribe the widget to changes.
  static AppData read(BuildContext context) => context.getInheritedWidgetOfExactType<Scope>()!.notifier!;
}

/// The app for one signed-in account.
class ExpenseApp extends StatefulWidget {
  const ExpenseApp({super.key, this.messenger, required this.session, required this.data, required this.today, required this.device, required this.lock});
  final GlobalKey<ScaffoldMessengerState>? messenger;
  final Session session;
  final AppData data;
  final String Function() today;
  final Device device;
  final AppLock lock;

  @override
  State<ExpenseApp> createState() => _ExpenseAppState();
}

class _ExpenseAppState extends State<ExpenseApp> with WidgetsBindingObserver {
  late var _current = widget.today().substring(0, 7);
  late final _month = ValueNotifier(_current);
  final _navigator = GlobalKey<NavigatorState>();

  /// Dots until the phone has said which it was.
  final _hidden = ValueNotifier(true);

  /// Whether something shared to the app is waiting to open.
  var _waiting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.data.addListener(_joined);
    widget.data.addListener(_addDue);
    widget.data.addListener(_openShared);
    widget.lock.addListener(_openShared);
    widget.device.watchFront(widget.lock.inFront);
    _addDue();
    _lookForShared();
    appearance.addListener(_redraw);
    widget.device.readAppearance().then((a) {
      if (mounted) appearance.value = a;
    });
    widget.device.readSwipe().then((on) {
      if (mounted) swipeToEdit.value = on;
    });
    (widget.device.readHidden(), widget.device.readWidgetsHidden(), widget.device.readRemind()).wait.then((kept) {
      if (!mounted) return;
      _hidden.value = kept.$1;
      widgetsHidden.value = kept.$2;
      remind.value = kept.$3;
      for (final l in _shownByPhone) {
        l.addListener(_tellPhone);
      }
      _tellPhone();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final state = WidgetsBinding.instance.lifecycleState;
      // Otherwise the phone says when the app comes to the front.
      if (mounted && !_guest && (state == null || state == AppLifecycleState.resumed)) widget.lock.askIfDue();
    });
  }

  late final _shownByPhone = <Listenable>[widget.data, widgetsHidden, _hidden, appearance, remind];
  Map<String, Object>? _told;
  String? _toldLater;

  /// Keeps the phone's Home Screen widgets and reminders the same as the app. Not
  /// with an empty copy that the account has yet to fill.
  void _tellPhone() {
    final data = widget.data;
    if (!data.guest && !(data.loaded && (data.confirmed || data.txs.isNotEmpty))) return;
    final later = renewalReminders(data.subscriptions, remind.value, hide: _hidden.value);
    if ('$later' != _toldLater) {
      _toldLater = '$later';
      widget.device.keepReminders(later).catchError((Object e) => debugPrint('Setting the reminders failed: ${e.runtimeType}'));
    }
    final now = widgetFacts(data, today: widget.today(), hide: _hidden.value || widgetsHidden.value);
    if (mapEquals(now, _told)) return;
    _told = now;
    widget.device.showWidgets(now).catchError((Object e) => debugPrint('Telling the widgets failed: ${e.runtimeType}'));
  }

  /// Colours are not handed down through the screens, so a change draws every one
  /// again, also those covered by another.
  void _redraw() {
    void again(Element e) {
      e.markNeedsBuild();
      e.visitChildren(again);
    }

    again(context as Element);
  }

  @override
  void didChangePlatformBrightness() => _redraw();

  /// App Lock hides nothing until there are someone's records to hide.
  bool get _locked => widget.lock.locked && !widget.data.guest;
  late var _guest = widget.data.guest;
  void _joined() {
    if (_guest == widget.data.guest) return;
    setState(() => _guest = widget.data.guest);
    widget.lock.askIfDue();
  }

  Future<void> _lookForShared() async {
    final waiting = await widget.device.hasShared();
    if (!mounted) return;
    setState(() => _waiting = waiting);
    await _openShared();
  }

  /// Waits for the unlock, and for the records that show a duplicate. Until
  /// then the phone keeps what was shared, even if it stops the app.
  Future<void> _openShared() async {
    if (!_waiting || _locked || !widget.data.loaded) return;
    setState(() => _waiting = false);
    FocusManager.instance.primaryFocus?.unfocus();
    final asked = await widget.device.takeAsked(), here = _navigator.currentContext;
    if (asked != null && here != null && here.mounted) {
      unawaited(switch (asked) {
        'out' => openEntry(here, type: TxType.personal),
        'in' => openEntry(here, type: TxType.borrowed),
        'lent' => openEntry(here, type: TxType.lent),
        'renewals' => openPage<void>(here, const SubscriptionsScreen()),
        _ => addEntry(here),
      });
    }
    for (var s = await widget.device.takeShared(); s != null; s = await widget.device.takeShared()) {
      final navigator = _navigator.currentContext;
      if (navigator == null || !navigator.mounted) return;
      unawaited(openPage<void>(navigator, ImportScreen(s)));
    }
  }

  /// Records subscription payments that have come due. After a refused save it
  /// waits for the user to try again.
  void _addDue() {
    if (widget.data.loaded && widget.data.error == null) widget.data.addDueSubscriptions(widget.today());
  }

  /// Opened again, perhaps on another day: follow the new month unless the
  /// user had chosen an older one.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden) widget.lock.left();
    // Being merely inactive can also be a screenshot; the phone tells the rest.
    if (state != AppLifecycleState.inactive) widget.lock.inFront(state == AppLifecycleState.resumed);
    // Drawing starts again at inactive, before the app is resumed.
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.resumed) widget.lock.returned();
    if (state != AppLifecycleState.resumed) return;
    if (!_guest) widget.lock.askIfDue();
    final now = widget.today().substring(0, 7);
    if (_month.value == _current) _month.value = now;
    setState(() => _current = now);
    widget.data.refresh(); // and then adds what is due
    _tellPhone();
    _lookForShared();
  }

  /// While locked, going back leaves the app instead of moving about under it.
  @override
  Future<bool> didPopRoute() async {
    if (!_locked) return false;
    await widget.device.leaveApp();
    return true;
  }

  @override
  void dispose() {
    widget.data.removeListener(_joined);
    widget.data.removeListener(_addDue);
    widget.data.removeListener(_openShared);
    widget.lock.removeListener(_openShared);
    appearance.removeListener(_redraw);
    for (final l in _shownByPhone) {
      l.removeListener(_tellPhone);
    }
    WidgetsBinding.instance.removeObserver(this);
    _month.dispose();
    _hidden.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Rupolog',
    scaffoldMessengerKey: widget.messenger,
    navigatorKey: _navigator,
    debugShowCheckedModeBanner: false,
    theme: appTheme(),
    builder: (context, child) => AnnotatedRegion(
      value: _bars(),
      child: Scope(
        data: widget.data,
        clock: widget.today,
        month: _month,
        device: widget.device,
        lock: widget.lock,
        session: widget.session,
        child: LockGate(
          lock: widget.lock,
          device: widget.device,
          waiting: _waiting,
          off: _guest,
          session: widget.session,
          child: HideAmounts(
            notifier: _hidden,
            child: _Trouble(child: child!),
          ),
        ),
      ),
    ),
    home: const Shell(),
  );
}

/// The clock and the buttons of the phone itself, readable on the page.
SystemUiOverlayStyle _bars() {
  final page = dark ? Colors.black : const Color(0xFFF1FBFD), ink = dark ? Brightness.light : Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: kIsWeb ? page : Colors.transparent, // a browser colours its own bar with it
    statusBarIconBrightness: ink,
    statusBarBrightness: dark ? Brightness.dark : Brightness.light,
    systemNavigationBarColor: page,
    systemNavigationBarIconBrightness: ink,
  );
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  var _tab = 0;
  var _pages = PageController();

  /// Keeps the pages as they are when the window becomes wide or narrow.
  final _keep = GlobalKey();

  void _go(int tab) {
    if (!_pages.hasClients) {
      // Nothing to swipe yet; start on this page when there is.
      _pages.dispose();
      _pages = PageController(initialPage: tab);
      setState(() => _tab = tab);
    } else if (!MediaQuery.disableAnimationsOf(context) && !isWide(context)) {
      _pages.animateToPage(tab, duration: const Duration(milliseconds: 340), curve: Curves.easeOutCubic);
    } else {
      _pages.jumpToPage(tab);
    }
  }

  void _arrived(int tab) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _tab = tab);
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = Scope.of(context), wide = isWide(context), device = Scope.deviceOf(context);
    void add() => data.loaded ? addEntry(context) : null;
    // The pages are taken away while records load, as after the first sign-in.
    // They come back on the tab that the dock shows.
    if (!_pages.hasClients && _pages.initialPage != _tab) {
      _pages.dispose();
      _pages = PageController(initialPage: _tab);
    }
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (left, _) {
        if (!left) _go(0);
      },
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        body: Backdrop(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (wide) SideBar(index: _tab, onTab: _go, onAdd: add, onAndroid: device.inBrowser ? () => device.openLink(androidApp) : null),
              Expanded(
                child: Stack(
                  key: _keep,
                  children: [
                    if (!data.loaded)
                      Backdrop(
                        child: Center(
                          child: data.error == null
                              ? const CircularProgressIndicator()
                              : Padding(
                                  padding: const EdgeInsets.fromLTRB(32, 0, 32, dockSpace),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      const FieldWarning('Your records could not be loaded.'),
                                      const SizedBox(height: 16),
                                      PillButton(label: 'Try again', onTap: data.retry),
                                      const SizedBox(height: 10),
                                      const _AccountButton(),
                                    ],
                                  ),
                                ),
                        ),
                      )
                    else if (!data.confirmed && data.txs.isEmpty && data.people.isEmpty && data.wishes.isEmpty && data.subscriptions.isEmpty)
                      const Backdrop(
                        child: Center(
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(32, 0, 32, dockSpace),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [EmptyNote('Waiting for the internet. Records saved to your account will appear here.'), _AccountButton()],
                            ),
                          ),
                        ),
                      )
                    else
                      PageView(
                        controller: _pages,
                        physics: wide ? const NeverScrollableScrollPhysics() : null,
                        onPageChanged: _arrived,
                        children: [
                          HomeScreen(onSeeAll: () => _go(1)),
                          const ActivityScreen(),
                          const PeopleScreen(),
                          const WishlistScreen(),
                        ],
                      ),
                    if (data.loaded && !data.confirmed)
                      Positioned(left: 24, right: 24, bottom: (wide ? 24 : 96) + MediaQuery.paddingOf(context).bottom, child: const _CopyOnly()),
                    if (!wide)
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 18 + MediaQuery.paddingOf(context).bottom,
                        child: Dock(index: _tab, pages: _pages, onTab: _go, onAdd: add),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Home's way to Account, for when Home cannot be shown.
class _AccountButton extends StatelessWidget {
  const _AccountButton();
  @override
  Widget build(BuildContext context) => PillButton(label: 'Account', kind: PillKind.plain, onTap: () => openPage<void>(context, const AccountScreen()));
}

/// Says that the account has not answered. Waits a little first, as it often
/// takes a moment.
class _CopyOnly extends StatefulWidget {
  const _CopyOnly();
  @override
  State<_CopyOnly> createState() => _CopyOnlyState();
}

class _CopyOnlyState extends State<_CopyOnly> {
  var _shown = false;
  late final _wait = Timer(const Duration(seconds: 4), () => setState(() => _shown = true));

  @override
  void initState() {
    super.initState();
    _wait;
  }

  @override
  void dispose() {
    _wait.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => !_shown
      ? const SizedBox()
      : Center(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: mist,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: hairline),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Semantics(
                liveRegion: true,
                child: Text('No internet. Showing only what is saved on this device.', textAlign: TextAlign.center, style: type(14, weight: 600)),
              ),
            ),
          ),
        );
}

/// Shows a failed save or load above whatever screen is open.
class _Trouble extends StatelessWidget {
  const _Trouble({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final data = Scope.of(context);
    return Stack(
      children: [
        child,
        if (data.loaded && data.error != null)
          Positioned(
            left: 16,
            right: 16,
            top: MediaQuery.paddingOf(context).top,
            child: Material(
              type: MaterialType.transparency,
              child: Semantics(
                button: true,
                child: GestureDetector(onTap: data.retry, child: const FieldWarning('Your records could not be saved or loaded just now. Tap to try again.')),
              ),
            ),
          ),
      ],
    );
  }
}

/// Room under the last row so the dock never covers it.
const dockSpace = 136.0;

/// The same for the four tabs, which have a side bar instead when it is wide.
double tabSpace(BuildContext context) => isWide(context) ? 24 : dockSpace;
