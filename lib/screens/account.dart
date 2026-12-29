import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../device.dart';
import '../look.dart';
import '../reminder.dart';

const _delays = {0: 'Immediately', 1: 'After 1 minute', 5: 'After 5 minutes'};

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final upi = Scope.of(context).upi, lock = Scope.lockOf(context);
    const arrow = AppIcon('right', size: 20, color: navy, stroke: 2);
    return ListenableBuilder(
      listenable: lock,
      builder: (context, _) => AppPage(
        title: 'Account',
        children: [
          const SectionTitle('Settings'),
          SolidList(
            children: [
              RowTile(leading: const AppIcon('upi'), title: 'My UPI ID', sub: upi.isEmpty ? 'Not set' : upi, end: arrow, onTap: () => editUpi(context)),
            ],
          ),
          const SectionTitle('Privacy'),
          SolidList(
            children: [
              SwitchRow(
                icon: 'lock',
                label: 'App Lock',
                sub: 'Uses your phone’s fingerprint, face or screen lock',
                on: lock.setting.on,
                onTap: () => _change(context, LockSetting(on: !lock.setting.on)),
              ),
              if (lock.setting.on)
                RowTile(leading: const AppIcon('hist'), title: 'Lock again', sub: _delays[lock.setting.minutes], end: arrow, onTap: () => _pickDelay(context)),
            ],
          ),
        ],
      ),
    );
  }

  static Future<void> _pickDelay(BuildContext context) async {
    final now = Scope.lockOf(context).setting.minutes;
    final minutes = await showSheet<int>(
      context,
      title: 'Lock again',
      text: 'After you leave the app.',
      children: (context, _) => [
        for (final MapEntry(:key, :value) in _delays.entries) OptionRow(label: value, selected: key == now, onTap: () => Navigator.pop(context, key)),
      ],
    );
    if (minutes != null && minutes != now && context.mounted) await _change(context, LockSetting(on: true, minutes: minutes));
  }

  static Future<void> _change(BuildContext context, LockSetting s) async {
    final device = Scope.deviceOf(context), result = await Scope.lockOf(context).change(s);
    if (!context.mounted) return;
    switch (result) {
      case AuthResult.ok:
        toast(context, s.on ? 'App Lock is on' : 'App Lock is off');
      case AuthResult.cancelled:
        break;
      case AuthResult.notSetUp:
        final open = await confirm(
          context,
          title: 'Set a screen lock first',
          text:
              'App Lock uses the fingerprint, face, PIN or pattern that unlocks your phone, and this phone has none. '
              'Add one in your phone’s security settings, then come back.',
          yes: 'Open phone settings',
        );
        if (open) await device.openSecuritySettings();
      case AuthResult.lockedOut:
        toast(context, 'Too many tries. Wait a moment, then try again.');
      case AuthResult.failed:
        toast(context, 'That did not work. Please try again.');
    }
  }
}

/// Sets or removes the UPI ID that goes into reminders. Returns the new one.
Future<String?> editUpi(BuildContext context) {
  final data = Scope.read(context), upi = TextEditingController(text: data.upi);
  String? warning;
  return showSheet<String>(
    context,
    title: 'Your UPI ID',
    text: 'It goes into the reminders you send. The app never moves money.',
    children: (context, setState) => [
      LabeledField(
        label: 'UPI ID',
        hint: 'name@bank',
        controller: upi,
        keyboard: TextInputType.emailAddress,
        maxLength: 80,
        warning: warning,
        onChanged: (_) => warning == null ? null : setState(() => warning = null),
      ),
      const SizedBox(height: 18),
      PillButton(
        label: 'Save',
        onTap: () {
          final id = upi.text.trim();
          if (!validUpi(id)) return setState(() => warning = 'Enter a UPI ID like name@bank.');
          data.saveUpi(id);
          Navigator.pop(context, id);
        },
      ),
      if (data.upi.isNotEmpty) ...[
        const SizedBox(height: 10),
        PillButton(
          label: 'Remove',
          kind: PillKind.plain,
          onTap: () {
            data.saveUpi('');
            Navigator.pop(context, '');
          },
        ),
      ],
      const SizedBox(height: 10),
      PillButton(label: 'Cancel', kind: PillKind.plain, onTap: () => Navigator.pop(context)),
    ],
  );
}
