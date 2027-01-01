import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../about.dart';
import '../app.dart';
import '../look.dart';
import 'about.dart';
import 'common.dart';

/// The foot of the website, as on the owner's other sites. The phone app has
/// the same in Account.
Widget? siteFooter(BuildContext context) => Scope.deviceOf(context).inBrowser ? const SiteFooter() : null;

class SiteFooter extends StatelessWidget {
  const SiteFooter({super.key});

  static const _gitHub =
      '<svg viewBox="0 0 16 16"><path d="M8 0a8 8 0 0 0-2.53 15.59c.4.07.55-.17.55-.38v-1.49c-2.23.48-2.7-.95-2.7-.95-.36-.92-.89-1.17-.89-1.17-.73-.5.06-.49.06-.49.81.06 1.24.83 1.24.83.71 1.22 1.87.87 2.33.67.07-.52.28-.87.51-1.07-1.78-.2-3.64-.89-3.64-3.95 0-.87.31-1.59.82-2.15-.08-.2-.36-1.02.08-2.12 0 0 .67-.21 2.2.82a7.64 7.64 0 0 1 4 0c1.53-1.03 2.2-.82 2.2-.82.44 1.1.16 1.92.08 2.12.51.56.82 1.28.82 2.15 0 3.07-1.87 3.75-3.65 3.95.29.25.55.73.55 1.48v2.19c0 .21.15.46.55.38A8 8 0 0 0 8 0Z"/></svg>';
  static const _instagram =
      '<svg viewBox="0 0 24 24" fill="none" stroke="#000" stroke-width="2"><rect x="3" y="3" width="18" height="18" rx="5"/><circle cx="12" cy="12" r="4"/><circle cx="17.5" cy="6.5" r="1.1" fill="#000" stroke="none"/></svg>';

  @override
  Widget build(BuildContext context) {
    final ink = inkSoft;
    void open(String link) => Scope.deviceOf(context).openLink(link);
    Widget icon(String drawing, String label, String link) => Pressable(
      onTap: () => open(link),
      semanticLabel: label,
      radius: 24,
      child: SizedBox.square(
        dimension: 48,
        child: Center(
          child: SvgPicture.string(drawing, width: 22, height: 22, colorFilter: ColorFilter.mode(ink, BlendMode.srcIn), excludeFromSemantics: true),
        ),
      ),
    );
    Widget words(String label, VoidCallback onTap) => Pressable(
      onTap: onTap,
      radius: 14,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        child: Text(label, style: type(15, weight: 500, color: ink)),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 40),
      child: Column(
        children: [
          Divider(height: 1, thickness: 1, color: dark ? hairline : const Color(0x667FA3AC)),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              icon(_gitHub, 'Ayus’s GitHub profile', ownerGitHub),
              icon(_instagram, 'Ayus’s Instagram profile', ownerInstagram),
              words('Privacy', () => openPage<void>(context, const PrivacyScreen())),
              words('Terms', () => openPage<void>(context, const TermsScreen())),
              words('Contact', () => contactUs(context)),
              if (!isWide(context)) words('Android app', () => open(androidApp)), // else in the side bar
              words('View source on GitHub', () => open(sourceCode)),
            ],
          ),
        ],
      ),
    );
  }
}
