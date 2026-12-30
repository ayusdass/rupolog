import 'dart:ffi';
import 'dart:io';
import 'dart:math';

import 'package:ffi/ffi.dart';
import 'package:material_ui/material_ui.dart';

import 'device.dart';
import 'look.dart';

final class _Timespec extends Struct {
  @Long()
  external int seconds;
  @Long()
  external int nanoseconds;
}

final _clockGettime = DynamicLibrary.process().lookupFunction<Int32 Function(Int32, Pointer<_Timespec>), int Function(int, Pointer<_Timespec>)>(
  'clock_gettime',
);

/// Time since the phone started, sleep included. Unlike the date and time,
/// nobody can set it to make the app think it was left only a moment ago.
Duration sinceBoot() {
  final t = calloc<_Timespec>();
  try {
    // CLOCK_BOOTTIME on Android, CLOCK_MONOTONIC on Apple systems.
    if (_clockGettime(Platform.isAndroid || Platform.isLinux ? 7 : 6, t) != 0) throw StateError('no system timer');
    return Duration(seconds: t.ref.seconds, microseconds: t.ref.nanoseconds ~/ 1000);
  } finally {
    calloc.free(t);
  }
}

/// Whether an app left at [left] must be locked again. Both are times since
/// the phone started.
bool shouldLock(LockSetting s, {required Duration left, required Duration now}) {
  final away = now - left;
  return s.on && (away.isNegative || away >= Duration(minutes: s.minutes));
}

/// Locks the app, and opens it with the phone's own check.
class AppLock extends ChangeNotifier {
  AppLock(this._device, this._setting, {this._now = sinceBoot}) : _locked = _setting.on {
    if (_setting.on) _device.hidePreview(true);
  }

  final Device _device;
  final Duration Function() _now;
  LockSetting _setting;
  bool _locked;
  AuthResult? _problem;
  Duration? _left, _answered;

  /// Whether to ask by itself as soon as the app is in front.
  late var _due = _setting.on;
  var _asking = false, _visiting = false, _leftOnVisit = false, _covered = false;

  LockSetting get setting => _setting;
  bool get locked => _locked;

  /// Hidden for a moment while the app is not in front, as in recent apps.
  bool get covered => _covered;

  /// Why the last try to unlock did not work.
  AuthResult? get problem => _problem;

  Future<AuthResult> _ask(String reason) async {
    if (_asking) return AuthResult.cancelled;
    _asking = true;
    try {
      return await _device.authenticate(reason);
    } finally {
      _asking = false;
      _answered = _now();
    }
  }

  /// Locks at once, if App Lock is on.
  void relock() {
    if (!_setting.on) return;
    _locked = _due = true;
    _problem = null;
    notifyListeners();
  }

  /// Asks without a tap, once each time the app is opened or returned to.
  /// After that the user has the Unlock button.
  void askIfDue() {
    if (!_due || !_locked) return;
    _due = false;
    unlock();
  }

  Future<void> unlock() async {
    final r = await _ask('Unlock your records');
    _problem = r == AuthResult.ok || r == AuthResult.cancelled ? null : r;
    if (r == AuthResult.ok) _locked = false;
    notifyListeners();
  }

  /// Turning the lock on, off, or giving it longer needs the phone's check.
  Future<AuthResult> change(LockSetting s) async {
    final stricter = _setting.on && s.on && s.minutes <= _setting.minutes;
    if (!stricter) {
      final r = await _ask(s.on ? 'Confirm it is you to change App Lock' : 'Confirm it is you to turn off App Lock');
      if (r != AuthResult.ok) return r;
    }
    await _device.writeLock(s);
    await _device.hidePreview(s.on);
    _setting = s;
    notifyListeners();
    return AuthResult.ok;
  }

  /// Runs something that briefly opens another part of the phone for the app,
  /// such as the contact picker. Coming straight back does not lock, but
  /// staying away does. The phone's own check is treated the same way.
  Future<T> visit<T>(Future<T> Function() trip) async {
    _visiting = true;
    try {
      return await trip();
    } finally {
      _visiting = false;
    }
  }

  void left() {
    if (_left != null) return;
    _left = _now();
    // Phones differ in whether the answer or the return is reported first.
    _leftOnVisit = _visiting || _asking;
  }

  /// Android shows the app itself, not a saved picture, right after it is
  /// left, so it has to cover its own contents.
  void inFront(bool front) {
    final cover = !front && _setting.on && !_asking && !_visiting;
    if (cover == _covered) return;
    _covered = cover;
    notifyListeners();
  }

  /// Safe to call more than once, and before the app is drawn again.
  void returned() {
    final left = _left;
    _left = null;
    if (left == null) return;
    if (_locked) {
      // Coming back from the phone's own prompt is not a new visit.
      final answered = _answered;
      if (!_asking && (answered == null || _now() - answered > const Duration(seconds: 2))) _due = true;
      return;
    }
    final s = _leftOnVisit ? LockSetting(on: _setting.on, minutes: max(2, _setting.minutes)) : _setting;
    if (!shouldLock(s, left: left, now: _now())) return;
    _locked = _due = true;
    _problem = null;
    FocusManager.instance.primaryFocus?.unfocus();
    notifyListeners();
  }
}

/// Covers the whole app while it is locked, keeping open forms underneath.
class LockGate extends StatelessWidget {
  const LockGate({super.key, required this.lock, required this.device, this.waiting = false, required this.child});
  final AppLock lock;
  final Device device;

  /// Whether something shared to the app will open after unlocking.
  final bool waiting;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: lock,
    child: child,
    builder: (context, app) => Stack(
      children: [
        // Not drawn, not read aloud and not tappable, but not forgotten.
        Visibility(visible: !lock.locked && !lock.covered, maintainState: true, maintainAnimation: true, maintainSize: true, child: app!),
        if (lock.covered && !lock.locked) const Backdrop(child: Center(child: AppIcon('lock', size: 48))),
        if (lock.locked) _LockScreen(lock, device, waiting),
      ],
    ),
  );
}

class _LockScreen extends StatelessWidget {
  const _LockScreen(this.lock, this.device, this.waiting);
  final AppLock lock;
  final Device device;
  final bool waiting;

  @override
  Widget build(BuildContext context) {
    final problem = switch (lock.problem) {
      AuthResult.notSetUp => 'Your phone has no screen lock now. Add one in your phone’s settings, then unlock here.',
      AuthResult.lockedOut => 'Too many tries. Wait a moment, then try again.',
      AuthResult.failed => 'That did not work. Please try again.',
      _ => null,
    };
    return Material(
      child: Backdrop(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(32),
              child: Column(
                children: [
                  Container(
                    width: 84,
                    height: 84,
                    decoration: const BoxDecoration(color: Color(0xFFBFE9E4), shape: BoxShape.circle),
                    child: const Center(child: AppIcon('lock', size: 38)),
                  ),
                  const SizedBox(height: 16),
                  Semantics(header: true, child: Text('Locked', style: type(28, weight: 700, tight: -.03))),
                  const SizedBox(height: 6),
                  Text(
                    waiting ? 'A shared payment is waiting. Unlock to see it.' : 'Unlock to see your records.',
                    textAlign: TextAlign.center,
                    style: type(16, color: muted),
                  ),
                  if (problem != null) FieldWarning(problem),
                  const SizedBox(height: 22),
                  PillButton(label: 'Unlock', onTap: lock.unlock),
                  if (lock.problem == AuthResult.notSetUp) ...[
                    const SizedBox(height: 10),
                    PillButton(label: 'Open phone settings', kind: PillKind.plain, onTap: device.openSecuritySettings),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
