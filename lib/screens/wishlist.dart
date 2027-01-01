import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../ledger.dart';
import '../look.dart';
import '../money.dart';
import 'common.dart';
import 'footer.dart';
import 'sign_in.dart';
import 'entry_form.dart';

class WishlistScreen extends StatelessWidget {
  const WishlistScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final wishes = Scope.of(context).wishes;
    return AppPage(
      title: 'Wishlist',
      back: false,
      bottomSpace: tabSpace(context),
      footer: siteFooter(context),
      bottom: PillButton(label: 'Add item', icon: 'plus', kind: PillKind.glass, big: true, onTap: () => _edit(context)),
      children: [
        GlassCard(
          main: true,
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Planned to buy', style: type(18.5, weight: 600)),
              BigAmount(rupees(wishes.fold(0, (a, w) => a + w.paise)), size: 47),
              Text('Not counted in your spending', style: type(15.5, color: onCard(muted))),
            ],
          ),
        ),
        const SectionTitle('Items'),
        if (wishes.isEmpty)
          const EmptyNote('Add something you want to buy later.')
        else
          SolidList(
            children: [
              for (final w in wishes)
                SwipeToEdit(
                  onEdit: () => _edit(context, w),
                  child: RowTile(
                    leading: SoftCircle(
                      tint: personTint(w.name),
                      child: AppIcon('love', size: 21, color: personTint(w.name).color),
                    ),
                    title: w.name,
                    sub: Uri.tryParse(w.link)?.host.replaceFirst(RegExp(r'^www\.'), ''),
                    amount: rupees(w.paise),
                    onTap: () => _edit(context, w),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// The web link in what someone typed or pasted, which is often a whole
/// message. Empty when nothing was typed, null when there is no link.
String? webLink(String text) {
  final s = text.trim();
  if (s.isEmpty) return '';
  final found = RegExp(r'https?://\S+', caseSensitive: false).firstMatch(s)?[0]?.replaceFirst(RegExp(r'[.,;)\]]+$'), '');
  final link = found ?? (RegExp(r'^[\w-]+(\.[\w-]+)+([/?#]\S*)?$').hasMatch(s) ? 'https://$s' : '');
  return link.length <= 2000 && (Uri.tryParse(link)?.host.contains('.') ?? false) ? link : null;
}

Future<void> _edit(BuildContext context, [Wish? wish]) async {
  final data = Scope.read(context);
  final name = TextEditingController(text: wish?.name), price = TextEditingController(text: wish == null ? '' : plain(wish.paise));
  final link = TextEditingController(text: wish?.link), device = Scope.deviceOf(context);
  String? nameError, priceError, linkError;

  /// What the fields say now, falling back to what was saved.
  Wish typed(Wish w) => Wish(id: w.id, name: name.text.trim().isEmpty ? w.name : name.text.trim(), paise: parsePaise(price.text) ?? w.paise);
  final bought = await showSheet<Wish>(
    context,
    title: wish?.name ?? 'Add to wishlist',
    children: (context, setState) {
      Future<void> save() async {
        final n = name.text.trim(), p = parsePaise(price.text), l = webLink(link.text);
        if (n.isEmpty || p == null || l == null) {
          return setState(() {
            nameError = n.isEmpty ? 'Enter what you want to buy.' : null;
            priceError = p == null ? 'Enter a price above ₹0.' : null;
            linkError = l == null ? 'Enter a web link, like https://shop.com/item.' : null;
          });
        }
        if (!await signedIn(context) || !context.mounted) return;
        final w = Wish(id: wish?.id ?? data.newId(), name: n, paise: p, link: l);
        data.saveWish(w);
        toast(
          context,
          wish == null ? 'Saved' : 'Changes saved',
          high: true,
          undo: () => data.putBack(wish: wish, withoutWish: wish == null ? w.id : null),
        );
        Navigator.pop(context);
      }

      return [
        if (wish != null) ...[
          const SizedBox(height: 10),
          PillButton(label: 'I bought it', icon: 'bag', onTap: () => Navigator.pop(context, typed(wish))),
          if (wish.link.isNotEmpty) ...[
            const SizedBox(height: 10),
            PillButton(
              label: 'Open link',
              icon: 'link',
              kind: PillKind.plain,
              onTap: () async {
                if (!await device.openLink(wish.link)) setState(() => linkError = 'That link could not be opened.');
              },
            ),
          ],
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('“I bought it” opens Add expense, filled in for you.', style: type(14.5, color: muted)),
          ),
        ],
        LabeledField(
          label: 'What do you want to buy?',
          hint: 'Jeans',
          controller: name,
          warning: nameError,
          onChanged: (_) => nameError == null ? null : setState(() => nameError = null),
        ),
        LabeledField(
          label: 'Price in rupees',
          hint: '0',
          controller: price,
          keyboard: const TextInputType.numberWithOptions(decimal: true),
          warning: priceError,
          formatters: [AmountFormatter((m) => m == priceError ? null : setState(() => priceError = m))],
        ),
        LabeledField(
          label: 'Link (optional)',
          hint: 'Paste it from the shop',
          controller: link,
          keyboard: TextInputType.url,
          maxLength: 3000,
          warning: linkError,
          onChanged: (_) => linkError == null ? null : setState(() => linkError = null),
        ),
        const SizedBox(height: 18),
        PillButton(label: wish == null ? 'Add item' : 'Save changes', kind: wish == null ? PillKind.primary : PillKind.plain, onTap: save),
        if (wish != null) ...[
          const SizedBox(height: 10),
          PillButton(
            label: 'Remove from list',
            kind: PillKind.plain,
            onTap: () {
              data.deleteWish(wish.id);
              toast(context, 'Removed', high: true, undo: () => data.putBack(wish: wish));
              Navigator.pop(context);
            },
          ),
        ],
        const SizedBox(height: 10),
        PillButton(label: 'Cancel', kind: PillKind.plain, onTap: () => Navigator.pop(context)),
      ];
    },
  );
  if (bought != null && context.mounted) {
    await openEntry(context, paise: bought.paise, note: bought.name, category: 'Shopping', wishId: bought.id);
  }
}
