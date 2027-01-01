import 'package:material_ui/material_ui.dart';

import '../about.dart';
import '../app.dart';
import '../look.dart';
import '../vanish.dart';

/// Asks, then downloads the app file. This app is not in the Play Store.
Future<void> _offer(BuildContext context, String version) async {
  final device = Scope.deviceOf(context);
  final yes = await confirm(
    context,
    title: 'Version $version is ready',
    text:
        'Your browser downloads the file. Open it, then tap Update. If your phone asks, allow the browser to install apps. '
        'Do not remove this app first. Your records stay as they are.',
    yes: 'Download',
    no: 'Not now',
  );
  if (!yes || !context.mounted) return;
  if (!await device.openLink(appFile(version)) && context.mounted) toast(context, 'No browser opened. Please try again.');
}

/// Looks for a newer version when tapped.
class UpdateRow extends StatefulWidget {
  const UpdateRow({super.key});
  @override
  State<UpdateRow> createState() => _UpdateRowState();
}

class _UpdateRowState extends State<UpdateRow> {
  var _busy = false;

  Future<void> _look() async {
    if (_busy) return;
    setState(() => _busy = true);
    final newest = await Scope.deviceOf(context).newestVersion();
    if (!mounted) return;
    setState(() => _busy = false);
    if (newest == null) return toast(context, 'Could not check. Look at your internet and try again.');
    if (!isNewer(newest)) return toast(context, 'You have the newest version.');
    await _offer(context, newest);
  }

  @override
  Widget build(BuildContext context) => RowTile(
    leading: const AppIcon('loop'),
    title: 'Update the app',
    sub: _busy ? 'Checking…' : 'You have version $appVersion',
    end: AppIcon('right', size: 20, color: navy, stroke: 2),
    onTap: _look,
  );
}

/// Says on Home that a newer version is out. Later puts it off to another day.
class UpdateNotice extends StatefulWidget {
  const UpdateNotice({super.key});
  @override
  State<UpdateNotice> createState() => _UpdateNoticeState();
}

class _UpdateNoticeState extends State<UpdateNotice> {
  String? _version, _day;
  final _card = GlobalKey<VanishState>();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final device = Scope.deviceOf(context), day = Scope.today(context);
    if (device.inBrowser || day == _day) return;
    _day = day;
    device.updateOn(day).then((v) {
      if (mounted) setState(() => _version = v != null && isNewer(v) ? v : null);
    });
  }

  Future<void> _later() async {
    Scope.deviceOf(context).updateLater(_day!);
    await _card.currentState?.go();
    if (mounted) setState(() => _version = null);
  }

  @override
  Widget build(BuildContext context) {
    final version = _version;
    if (version == null) return const SizedBox();
    return Vanish(
      key: _card,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: GlassCard(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                liveRegion: true,
                child: Row(
                  children: [
                    SoftCircle(tint: mintTint, size: 46, child: const AppIcon('down', size: 24)),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('A new version is ready', style: type(17, weight: 600)),
                          const SizedBox(height: 2),
                          Text('Version $version. You have $appVersion.', style: type(14.5, color: inkSoft, height: 1.35)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: PillButton(label: 'Update', onTap: () => _offer(context, version)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PillButton(label: 'Later', kind: PillKind.plain, onTap: _later),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
