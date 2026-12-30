import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../device.dart';
import '../look.dart';

/// Suggests adding the website to the Home Screen, until it is closed.
class HomeTip extends StatefulWidget {
  const HomeTip({super.key});

  @override
  State<HomeTip> createState() => _HomeTipState();
}

class _HomeTipState extends State<HomeTip> {
  var _way = AddHome.no;
  Timer? _again;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final device = Scope.deviceOf(context);
    if (_again != null || !device.inBrowser) return;
    // A browser may offer it only a moment after the page has opened.
    _again = Timer(const Duration(seconds: 2), () => _look(device));
    _look(device);
  }

  Future<void> _look(Device device) async {
    final closed = await device.readHomeTipClosed();
    if (mounted && !closed && _way != device.homeScreen) setState(() => _way = device.homeScreen);
  }

  void _close() {
    Scope.deviceOf(context).closeHomeTip();
    _again?.cancel();
    setState(() => _way = AddHome.no);
  }

  @override
  void dispose() {
    _again?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_way == AddHome.no) return const SizedBox();
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: GlassCard(
        padding: const EdgeInsets.fromLTRB(18, 14, 6, 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(borderRadius: BorderRadius.circular(11), child: Image.asset('assets/logo.png', width: 44, height: 44, excludeFromSemantics: true)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Keep Rupolog on ${isWide(context) ? 'this computer' : 'your Home Screen'}', style: type(16.5, weight: 600)),
                  const SizedBox(height: 3),
                  Text(switch (_way) {
                    AddHome.iPhone => 'It opens like an app. In Safari, tap Share, then Add to Home Screen.',
                    AddHome.menu => 'It opens like an app. Open the browser’s menu, then tap Add to Home screen.',
                    _ => 'It opens like an app, in its own window.',
                  }, style: type(14.5, color: const Color(0xFF2C4053), height: 1.4)),
                  if (_way == AddHome.button) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: 130,
                      child: PillButton(
                        label: 'Add',
                        onTap: () {
                          Scope.deviceOf(context).addToHomeScreen();
                          _close();
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
            IconAction('close', label: 'Close this suggestion', size: 20, color: muted, onTap: _close),
          ],
        ),
      ),
    );
  }
}
