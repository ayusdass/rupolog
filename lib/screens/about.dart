import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../about.dart';
import '../app.dart';
import '../look.dart';

class FaqScreen extends StatelessWidget {
  const FaqScreen({super.key});

  @override
  Widget build(BuildContext context) => AppPage(
    title: 'FAQs',
    bottom: PillButton(label: 'Ask something else', icon: 'mail', kind: PillKind.glass, big: true, onTap: () => contactUs(context)),
    children: [for (final q in faqs) _Question(q)],
  );
}

/// A question on glass that opens to show its answer.
class _Question extends StatefulWidget {
  const _Question(this.passage);
  final Passage passage;

  @override
  State<_Question> createState() => _QuestionState();
}

class _QuestionState extends State<_Question> {
  var _open = false;

  @override
  Widget build(BuildContext context) {
    final time = MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 240);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassCard(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              expanded: _open,
              child: Pressable(
                onTap: () => setState(() => _open = !_open),
                radius: 24,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 14, 16),
                  child: Row(
                    children: [
                      Expanded(child: Text(widget.passage.title, style: type(17, weight: 600, height: 1.3))),
                      const SizedBox(width: 10),
                      AnimatedRotation(turns: _open ? .5 : 0, duration: time, curve: Curves.easeOutCubic, child: const AppIcon('chev', size: 20, stroke: 2)),
                    ],
                  ),
                ),
              ),
            ),
            AnimatedSize(
              duration: time,
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: _open
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                      child: Text(widget.passage.text, style: type(16, color: const Color(0xFF2C4053), height: 1.45)),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }
}

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) => AppPage(
    title: 'About Rupolog',
    children: [
      GlassCard(
        padding: const EdgeInsets.fromLTRB(22, 28, 22, 26),
        child: Column(
          children: [
            ClipRRect(borderRadius: BorderRadius.circular(24), child: Image.asset('assets/logo.png', width: 96, height: 96, excludeFromSemantics: true)),
            const SizedBox(height: 14),
            Text('Rupolog', style: type(28, weight: 700, tight: -.03)),
            Text('Version $appVersion', style: type(15, color: muted)),
            const SizedBox(height: 18),
            Text(aboutText, textAlign: TextAlign.center, style: type(16.5, height: 1.45)),
          ],
        ),
      ),
      const SizedBox(height: 18),
      SolidList(
        children: [
          RowTile(
            leading: const AppIcon('doc'),
            title: 'Open source licences',
            sub: 'The free software inside Rupolog',
            end: const AppIcon('right', size: 20, color: navy, stroke: 2),
            onTap: () => showLicensePage(context: context, applicationName: 'Rupolog', applicationVersion: appVersion),
          ),
        ],
      ),
    ],
  );
}

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});
  @override
  Widget build(BuildContext context) => const _TextPage('Privacy policy', privacyIntro, privacy);
}

class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});
  @override
  Widget build(BuildContext context) => const _TextPage('Terms and conditions', termsIntro, terms);
}

class _TextPage extends StatelessWidget {
  const _TextPage(this.title, this.intro, this.passages);
  final String title, intro;
  final List<Passage> passages;

  @override
  Widget build(BuildContext context) => AppPage(
    title: title,
    children: [
      GlassCard(child: Text(intro, style: type(16.5, weight: 500, height: 1.45))),
      for (final p in passages) ...[
        SectionTitle(p.title),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(p.text, style: type(16, color: const Color(0xFF2C4053), height: 1.5)),
        ),
      ],
    ],
  );
}

/// Opens an email to the maker. Nothing is sent until the user sends it.
Future<void> contactUs(BuildContext context) async {
  final device = Scope.deviceOf(context);
  final write = await showSheet<bool>(
    context,
    title: 'Contact us',
    text: 'Questions, ideas or something not working? Write to $contactEmail. A screenshot helps, but hide anything private first.',
    children: (context, _) => [
      const SizedBox(height: 14),
      PillButton(label: 'Write an email', icon: 'mail', onTap: () => Navigator.pop(context, true)),
      const SizedBox(height: 10),
      PillButton(label: 'Copy the address', kind: PillKind.plain, onTap: () => Navigator.pop(context, false)),
      const SizedBox(height: 10),
      PillButton(label: 'Cancel', kind: PillKind.plain, onTap: () => Navigator.pop(context)),
    ],
  );
  if (write == null) return;
  if (write && await device.openLink('mailto:$contactEmail?subject=Rupolog%20$appVersion')) return;
  await Clipboard.setData(const ClipboardData(text: contactEmail));
  if (context.mounted) toast(context, write ? 'No email app opened. The address is copied.' : 'Address copied');
}
