import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'device.dart';
import 'look.dart';

/// Whether an app left at [left] must be locked again. A clock moved back
/// counts as too long, so changing the time cannot keep it open.
bool shouldLock(LockSetting s, {required DateTime left, required DateTime now}) {
  final away = now.difference(left);
  return s.on && (away.isNegative || away >= Duration(minutes: s.minutes));
}

/// Locks the app, and opens it with the phone's own check.
class AppLock extends ChangeNotifier {
  AppLock(this._device, this._setting, {DateTime Function()? now}) : _now = now ?? DateTime.now, _locked = _setting.on {
    if (_setting.on) _device.hidePreview(true);
  }

  final Device _device;
  final DateTime Function() _now;
  LockSetting _setting;
  bool _locked;
  AuthResult? _problem;
  DateTime? _left;
  var _asking = false, _visiting = false, _leftOnVisit = false;

  LockSetting get setting => _setting;
  bool get locked => _locked;

  /// Why the last try to unlock did not work.
  AuthResult? get problem => _problem;

  Future<AuthResult> _ask(String reason) async {
    if (_asking) return AuthResult.cancelled;
    _asking = true; // the phone's prompt covers the app; that is not leaving it
    try {
      return await _device.authenticate(reason);
    } finally {
      _asking = false;
    }
  }

  Future<void> unlock() async {
    final r = await _ask('Unlock your records');
    _problem = r == AuthResult.ok || r == AuthResult.cancelled ? null : r;
    if (r == AuthResult.ok) {
      _locked = false;
      _left = null;
    }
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
  /// such as the contact picker. Coming straight back does not lock.
  Future<T> visit<T>(Future<T> Function() trip) async {
    _visiting = true;
    try {
      return await trip();
    } finally {
      _visiting = false;
    }
  }

  void left() {
    if (_asking || _left != null) return;
    _left = _now();
    _leftOnVisit = _visiting;
  }

  void returned() {
    final left = _left;
    _left = null;
    if (left == null || _locked) return;
    final s = _leftOnVisit ? LockSetting(on: _setting.on, minutes: max(2, _setting.minutes)) : _setting;
    if (!shouldLock(s, left: left, now: _now())) return;
    _locked = true;
    _problem = null;
    FocusManager.instance.primaryFocus?.unfocus();
    notifyListeners();
  }
}

/// Covers the whole app while it is locked, keeping open forms underneath.
class LockGate extends StatelessWidget {
  const LockGate({super.key, required this.lock, required this.device, required this.child});
  final AppLock lock;
  final Device device;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: lock,
    child: child,
    builder: (context, app) => Stack(
      children: [
        // Not drawn, not read aloud and not tappable, but not forgotten.
        Visibility(visible: !lock.locked, maintainState: true, maintainAnimation: true, maintainSize: true, child: app!),
        if (lock.locked) _LockScreen(lock, device),
      ],
    ),
  );
}

class _LockScreen extends StatelessWidget {
  const _LockScreen(this.lock, this.device);
  final AppLock lock;
  final Device device;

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
                    'Unlock to see your records.',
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
