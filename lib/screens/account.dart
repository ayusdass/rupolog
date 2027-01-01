import 'package:material_ui/material_ui.dart';

import '../about.dart';
import '../app.dart';
import '../copy.dart';
import '../device.dart';
import '../look.dart';
import '../passcode.dart';
import '../reminder.dart';
import 'about.dart';
import 'common.dart';
import 'delete_account.dart';
import 'sign_in.dart';
import 'update.dart';

const _delays = {0: 'Immediately', 1: 'After 1 minute', 5: 'After 5 minutes'};

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final upi = Scope.of(context).upi, lock = Scope.lockOf(context), account = Scope.sessionOf(context).account;
    final web = Scope.deviceOf(context).inBrowser;
    final arrow = AppIcon('right', size: 20, color: navy, stroke: 2);
    return ListenableBuilder(
      listenable: lock,
      builder: (context, _) => AppPage(
        title: 'Account',
        bottom: account == null
            ? null
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _SignOut(),
                  const SizedBox(height: 6),
                  Pressable(
                    onTap: () => openPage(context, const DeleteAccountScreen()),
                    radius: 24,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Center(
                        child: Text('Delete account', style: type(16, weight: 600, color: red)),
                      ),
                    ),
                  ),
                ],
              ),
        children: [
          if (account == null)
            GlassCard(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('You are not signed in', style: type(20, weight: 700)),
                  const SizedBox(height: 4),
                  Text('Sign in to save your records and get them back on any phone.', style: type(15.5, color: muted, height: 1.4)),
                  const SizedBox(height: 16),
                  PillButton(label: 'Sign in', onTap: () => signedIn(context, saving: false)),
                ],
              ),
            )
          else
            GlassCard(
              main: true,
              child: Row(
                children: [
                  Pressable(onTap: () => _changePicture(context), semanticLabel: 'Change profile picture', radius: 32, child: const MyAvatar(size: 64)),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(account.label, style: type(20, weight: 700)),
                        if (account.name.isNotEmpty) Text(account.email, style: type(14.5, color: onCard(muted), height: 1.35)),
                        const SizedBox(height: 6),
                        const _Sent(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SectionTitle('Settings'),
          SolidList(
            children: [
              const _Appearance(),
              ValueListenableBuilder(
                valueListenable: swipeToEdit,
                builder: (context, on, _) => SwitchRow(
                  icon: 'pen',
                  label: 'Hold and swipe to edit',
                  sub: 'Hold an entry, then swipe right',
                  on: on,
                  onTap: () => Scope.deviceOf(context).writeSwipe(swipeToEdit.value = !on),
                ),
              ),
              RowTile(leading: const AppIcon('upi'), title: 'My UPI ID', sub: upi.isEmpty ? 'Not set' : upi, end: arrow, onTap: () => editUpi(context)),
            ],
          ),
          if (account != null) ...[
            const SectionTitle('Privacy'),
            SolidList(
              children: [
                if (web)
                  SwitchRow(
                    icon: 'lock',
                    label: 'Passcode',
                    sub: '6 digits, asked for when this website is opened',
                    on: lock.setting.on,
                    onTap: () => lock.setting.on ? _changeCoded(context, const LockSetting()) : _choosePasscode(context),
                  )
                else
                  SwitchRow(
                    icon: 'lock',
                    label: 'App Lock',
                    sub: 'Uses your phone’s fingerprint, face or screen lock',
                    on: lock.setting.on,
                    onTap: () => _change(context, LockSetting(on: !lock.setting.on)),
                  ),
                if (lock.setting.on && !web)
                  SwitchRow(
                    icon: 'eye',
                    label: 'Show amounts on widgets',
                    sub: 'On the Home Screen, without unlocking',
                    on: lock.setting.widgets,
                    onTap: () => _change(context, LockSetting(on: true, minutes: lock.setting.minutes, widgets: !lock.setting.widgets)),
                  ),
                if (lock.setting.on)
                  RowTile(
                    leading: const AppIcon('hist'),
                    title: 'Lock again',
                    sub: _delays[lock.setting.minutes],
                    end: arrow,
                    onTap: () => _pickDelay(context),
                  ),
                RowTile(
                  leading: const AppIcon('down'),
                  title: 'Download my records',
                  sub: 'A file that opens in Excel or Google Sheets',
                  end: arrow,
                  onTap: () => _download(context),
                ),
              ],
            ),
          ],
          if (!web) const _WebCard(),
          const SectionTitle('Help and support'),
          SolidList(
            children: [
              RowTile(leading: const AppIcon('help'), title: 'FAQs', sub: 'Common questions', end: arrow, onTap: () => openPage(context, const FaqScreen())),
              RowTile(leading: const AppIcon('mail'), title: 'Contact us', sub: contactEmail, end: arrow, onTap: () => contactUs(context)),
            ],
          ),
          const SectionTitle('About'),
          SolidList(
            children: [
              if (!web) const UpdateRow(),
              if (!web)
                RowTile(
                  leading: const AppIcon('share'),
                  title: 'Share with friends',
                  sub: 'Sends the app file, for Android phones',
                  end: arrow,
                  onTap: () => _share(context),
                ),
              RowTile(leading: const AppIcon('info'), title: 'About Rupolog', end: arrow, onTap: () => openPage(context, const AboutScreen())),
              RowTile(leading: const AppIcon('shield'), title: 'Privacy policy', end: arrow, onTap: () => openPage(context, const PrivacyScreen())),
              RowTile(leading: const AppIcon('doc'), title: 'Terms and conditions', end: arrow, onTap: () => openPage(context, const TermsScreen())),
            ],
          ),
        ],
      ),
    );
  }

  static Future<void> _download(BuildContext context) async {
    final data = Scope.read(context), device = Scope.deviceOf(context), name = 'Rupolog-records-${Scope.today(context)}.csv';
    final ok = await Scope.lockOf(context).visit(() => device.saveCopy(name, recordsCsv(data)));
    if (!context.mounted) return;
    if (!ok) return toast(context, 'The file could not be saved. Please try again.');
    if (device.inBrowser) toast(context, 'Saved in your downloads. Keep the file private.');
  }

  static Future<void> _share(BuildContext context) async {
    if (!await Scope.deviceOf(context).shareApp() && context.mounted) toast(context, 'The app file could not be shared. Please try again.');
  }

  static Future<void> _changePicture(BuildContext context) async {
    final data = Scope.read(context), device = Scope.deviceOf(context), lock = Scope.lockOf(context);
    final google = Scope.sessionOf(context).account!.picture.isNotEmpty;
    final choose = await showSheet<bool>(
      context,
      title: 'Profile picture',
      text: 'Only you see it.',
      children: (context, _) => [
        const SizedBox(height: 10),
        PillButton(label: 'Choose a picture', onTap: () => Navigator.pop(context, true)),
        if (data.picture != null) ...[
          const SizedBox(height: 10),
          PillButton(label: google ? 'Use my Google picture' : 'Remove picture', kind: PillKind.plain, onTap: () => Navigator.pop(context, false)),
        ],
        const SizedBox(height: 10),
        PillButton(label: 'Cancel', kind: PillKind.plain, onTap: () => Navigator.pop(context)),
      ],
    );
    if (choose == false) data.savePicture(null);
    if (choose != true) return;
    try {
      final picture = await lock.visit(device.pickPicture);
      if (picture == null) return;
      if (picture.length > 290000) throw const FormatException('too large');
      data.savePicture(picture);
    } catch (e) {
      debugPrint('Choosing a picture failed: ${e.runtimeType}');
      if (context.mounted) toast(context, 'That picture could not be used. Please try another.');
    }
  }

  static Future<void> _pickDelay(BuildContext context) async {
    final old = Scope.lockOf(context).setting, now = old.minutes;
    final minutes = await showSheet<int>(
      context,
      title: 'Lock again',
      text: Scope.deviceOf(context).inBrowser ? 'After you leave the page.' : 'After you leave the app.',
      children: (context, _) => [
        for (final MapEntry(:key, :value) in _delays.entries) OptionRow(label: value, selected: key == now, onTap: () => Navigator.pop(context, key)),
      ],
    );
    if (minutes == null || minutes == now || !context.mounted) return;
    await (Scope.deviceOf(context).inBrowser ? _changeCoded : _change)(context, LockSetting(on: true, minutes: minutes, widgets: old.widgets));
  }

  static Future<void> _choosePasscode(BuildContext context) async {
    final code = CodeController(), again = CodeController(), device = Scope.deviceOf(context), lock = Scope.lockOf(context);
    String? problem;
    final chosen = await showSheet<String>(
      context,
      title: 'Choose a passcode',
      text: 'If you forget it, sign out and sign in with Google again. Your records come back.',
      children: (context, setState) => [
        CodeField(label: '6 digits', controller: code, autofocus: true),
        const SizedBox(height: 12),
        CodeField(label: 'The same again', controller: again),
        if (problem != null) FieldWarning(problem!),
        const SizedBox(height: 18),
        PillButton(
          label: 'Turn on',
          onTap: () {
            final p = weakPasscode(code.text) ?? (code.text == again.text ? null : 'The two are not the same.');
            p == null ? Navigator.pop(context, code.text) : setState(() => problem = p);
          },
        ),
        const SizedBox(height: 10),
        PillButton(label: 'Cancel', kind: PillKind.plain, onTap: () => Navigator.pop(context)),
      ],
    );
    if (chosen == null) return;
    await Passcode(device).choose(chosen);
    await lock.change(const LockSetting(on: true, minutes: 5), checked: true);
    if (context.mounted) toast(context, 'Passcode is on');
  }

  /// Turning the passcode off, or letting it wait longer, needs it.
  static Future<void> _changeCoded(BuildContext context, LockSetting s) async {
    final device = Scope.deviceOf(context), lock = Scope.lockOf(context);
    if (!lock.stricter(s)) {
      final right = await showSheet<bool>(
        context,
        title: 'Enter your passcode',
        children: (context, _) => [
          const SizedBox(height: 14),
          AskPasscode(device: device, onRight: () => Navigator.pop(context, true)),
          const SizedBox(height: 14),
          PillButton(label: 'Cancel', kind: PillKind.plain, onTap: () => Navigator.pop(context)),
        ],
      );
      if (right != true) return;
    }
    if (!s.on) await Passcode(device).remove();
    await lock.change(s, checked: true);
    if (context.mounted) toast(context, s.on ? 'Saved' : 'Passcode is off');
  }

  static Future<void> _change(BuildContext context, LockSetting s) async {
    final device = Scope.deviceOf(context), lock = Scope.lockOf(context), widgets = lock.setting.widgets, result = await lock.change(s);
    if (!context.mounted) return;
    switch (result) {
      case AuthResult.ok:
        final said = !s.on
            ? 'App Lock is off'
            : s.widgets == widgets
            ? 'App Lock is on'
            : s.widgets
            ? 'Widgets show amounts'
            : 'Widgets hide amounts';
        toast(context, said);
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

/// Light, dark, or whatever the phone or computer is set to.
class _Appearance extends StatelessWidget {
  const _Appearance();

  @override
  Widget build(BuildContext context) {
    final device = Scope.deviceOf(context), it = device.inBrowser ? 'device' : 'phone';
    Widget choice(Appearance a, String label) {
      final on = appearance.value == a;
      return Expanded(
        flex: a == Appearance.same ? 5 : 3,
        child: Semantics(
          inMutuallyExclusiveGroup: true,
          checked: on,
          child: Pressable(
            onTap: () {
              appearance.value = a;
              device.writeAppearance(a);
            },
            radius: 15,
            // A drop of glass on the chosen one.
            decoration: on
                ? BoxDecoration(
                    gradient: mintGlass,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: edge),
                    boxShadow: glow(0x263F9AA5, 8, 3),
                  )
                : const BoxDecoration(),
            child: SizedBox(
              height: 48,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      style: type(15, weight: on ? 600 : 500, color: on ? tealInk : inkSoft),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        RowTile(leading: const AppIcon('moon'), title: 'Appearance', sub: 'On this $it only'),
        Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(color: mist, borderRadius: BorderRadius.circular(18)),
          child: Row(children: [choice(Appearance.light, 'Light'), choice(Appearance.dark, 'Dark'), choice(Appearance.same, 'Same as $it')]),
        ),
      ],
    );
  }
}

/// Tells people with the phone app that the same records are on the web.
class _WebCard extends StatelessWidget {
  const _WebCard();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: GlassCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SoftCircle(tint: mintTint, size: 46, child: AppIcon('globe', size: 25)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Rupolog is on the web too', style: type(17, weight: 600)),
                    const SizedBox(height: 2),
                    Text('For an iPhone or a computer, with the same records.', style: type(14.5, color: inkSoft, height: 1.35)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          PillButton(
            label: 'Open $website',
            kind: PillKind.plain,
            onTap: () async {
              final ok = await Scope.deviceOf(context).openLink('https://$website');
              if (!ok && context.mounted) toast(context, 'No browser opened. The address is $website.');
            },
          ),
        ],
      ),
    ),
  );
}

/// Whether this phone's changes have reached the account.
class _Sent extends StatefulWidget {
  const _Sent();
  @override
  State<_Sent> createState() => _SentState();
}

class _SentState extends State<_Sent> {
  Future<bool>? _sent;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Asks again whenever the records change, as they do when one is sent.
    Scope.of(context);
    _sent = Scope.sessionOf(context).accounts.allSent();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _sent,
    builder: (context, s) => Text(switch (s.data) {
      null => 'Checking…',
      true => 'Everything is saved to your account',
      false => 'Some changes are waiting for the internet',
    }, style: type(14.5, weight: 600, height: 1.35)),
  );
}

class _SignOut extends StatefulWidget {
  const _SignOut();
  @override
  State<_SignOut> createState() => _SignOutState();
}

class _SignOutState extends State<_SignOut> {
  var _busy = false;

  Future<void> _ask() async {
    if (_busy) return;
    setState(() => _busy = true);
    final session = Scope.sessionOf(context), web = Scope.deviceOf(context).inBrowser, sent = await session.accounts.allSent();
    if (!mounted) return;
    setState(() => _busy = false);
    final yes = await (sent
        ? confirm(
            context,
            title: 'Sign out?',
            text: 'Your records stay in your account. The copy ${web ? 'in this browser' : 'on this phone'} is removed.',
            yes: 'Sign out',
          )
        : confirm(
            context,
            title: 'Some changes are not in your account yet',
            text: 'Connect to the internet and wait a moment, so nothing is lost.',
            yes: 'Sign out and lose them',
            no: 'Stay signed in',
          ));
    if (yes) await session.signOut();
  }

  @override
  Widget build(BuildContext context) => PillButton(label: _busy ? 'Checking…' : 'Sign out', kind: PillKind.glass, big: true, onTap: _ask);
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
        onTap: () async {
          final id = upi.text.trim();
          if (!validUpi(id)) return setState(() => warning = 'Enter a UPI ID like name@bank.');
          if (!await signedIn(context) || !context.mounted) return;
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
