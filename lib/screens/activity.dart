import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../ledger.dart';
import '../look.dart';
import 'common.dart';
import 'footer.dart';

class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key});
  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = Scope.of(context), today = Scope.today(context), searching = _query.text.trim().isNotEmpty;
    final txs = search(data.txs, _query.text, nameOf: (id) => data.person(id)?.name, today: today);
    final months = <String, List<Tx>>{};
    for (final t in txs) {
      (months[t.date.substring(0, 7)] ??= []).add(t);
    }
    return Backdrop(
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, box) => ListView(
            padding: EdgeInsets.fromLTRB(sideSpace(box.maxWidth), 0, sideSpace(box.maxWidth), tabSpace(context) + MediaQuery.paddingOf(context).bottom),
            children: [
              const PageHeader(title: 'Activity', back: false),
              if (data.txs.isEmpty) const EmptyNote('No transactions yet. Tap + to add your first.') else _searchBox(),
              if (searching)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 14, 4, 0),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(txs.isEmpty ? 'Nothing found' : '${txs.length} found', style: type(16, weight: 600, color: muted)),
                  ),
                ),
              for (final MapEntry(:key, :value) in months.entries) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
                  child: Semantics(
                    header: true,
                    child: Text(
                      monthLabel(key, today: today),
                      style: type(16, weight: 600, color: muted),
                    ),
                  ),
                ),
                SolidList(inset: 60, children: [for (final t in value) TxRow(t)]),
              ],
              ?siteFooter(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _searchBox() => Semantics(
    label: 'Search transactions',
    child: TextField(
      controller: _query,
      onChanged: (_) => setState(() {}),
      textInputAction: TextInputAction.search,
      autocorrect: false,
      style: type(17),
      decoration: InputDecoration(
        hintText: 'Search name, note, amount, date',
        hintStyle: type(17, color: const Color(0xFF5F7283)),
        filled: true,
        fillColor: const Color(0xFFFBFDFE),
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        suffixIcon: _query.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                icon: const Icon(Icons.close, color: muted),
                onPressed: () => setState(_query.clear),
              ),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: teal, width: 2),
        ),
      ),
    ),
  );
}
