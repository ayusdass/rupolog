import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../ledger.dart';
import '../look.dart';
import '../money.dart';
import '../receipt.dart';
import 'calculator.dart';
import 'common.dart';
import 'people.dart';
import 'sign_in.dart';
import 'split.dart';
import 'transaction.dart';

/// Opens the form. Returns true when [existing] was deleted.
Future<bool?> openEntry(BuildContext context, {Tx? existing, TxType? type, String? personId, int? paise, String? note, String? category, String? wishId}) =>
    openPage<bool>(context, EntryForm(existing: existing, type: type, personId: personId, paise: paise, note: note, category: category, wishId: wishId));

/// Asks which way the money went, then opens the form. The switch in the
/// form's title is easy to miss.
Future<void> addEntry(BuildContext context, {String? personId}) async {
  final incoming = await showSheet<bool>(
    context,
    title: 'What are you adding?',
    children: (context, _) => [
      const SizedBox(height: 14),
      IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: GlassTile(icon: 'up', label: 'Expense', sub: 'Money going out', onTap: () => Navigator.pop(context, false)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: GlassTile(icon: 'down', label: 'Money received', sub: 'Money coming in', onTap: () => Navigator.pop(context, true)),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      PillButton(label: 'Cancel', kind: PillKind.plain, onTap: () => Navigator.pop(context)),
    ],
  );
  if (incoming == null || !context.mounted) return;
  final owed = personId != null && balanceOf(Scope.read(context).txs, personId) > 0;
  final type = incoming
      ? (owed ? TxType.repaymentReceived : TxType.borrowed)
      : personId == null
      ? TxType.personal
      : TxType.lent;
  await openEntry(context, type: type, personId: personId);
}

class EntryForm extends StatefulWidget {
  const EntryForm({super.key, this.existing, this.type, this.personId, this.paise, this.note, this.category, this.wishId, this.receipt});
  final Tx? existing;
  final TxType? type;
  final String? personId, note, category, wishId;
  final int? paise;

  /// Fills the form in. The user checks it before anything is saved.
  final Receipt? receipt;

  @override
  State<EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends State<EntryForm> {
  late final Tx? _old = widget.existing;
  late final _receipt = widget.receipt;
  late var _type = _old?.type ?? widget.type ?? TxType.personal;
  late var _personId = _old?.personId ?? widget.personId;
  late final _merchant = TextEditingController(text: _old?.merchant ?? _receipt?.party);
  late final _amount = TextEditingController(
    text: switch (_old?.paise ?? widget.paise ?? _receipt?.paise) {
      final p? => plain(p),
      null => '',
    },
  );
  late final _note = TextEditingController(text: _old?.note ?? widget.note);
  late var _category = [_old?.category ?? '', widget.category ?? '', 'Other'].firstWhere((c) => c.isNotEmpty);
  BillSplit _split = noSplit;
  String _date = '';
  String? _refused, _error;
  var _busy = false;

  /// False while the user still has to say what an imported payment was.
  var _typeChosen = true;

  /// Whether an imported amount still has to be confirmed.
  late var _doubtful = _receipt?.paise != null && !_receipt!.sure;
  Object? _start;

  Object get _now => (_type, _amount.text, _date, _personId, _merchant.text, _note.text, _category, _split.friends.join(' '), _split.payer);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_start != null) return;
    _date = _old?.date ?? Scope.today(context);
    if (_receipt case final r?) _import(r);
    // An imported form always asks before it is left.
    _start = _receipt == null ? _now : Object();
    var amount = _amount.text;
    _amount.addListener(() {
      if (_amount.text != amount) _doubtful = false;
      amount = _amount.text;
    });
    for (final c in [_merchant, _amount, _note]) {
      c.addListener(() => setState(() => _error = null));
    }
  }

  /// Suggests a person only when exactly one has that name.
  void _import(Receipt r) {
    final data = Scope.read(context), name = r.party.toLowerCase(), named = data.people.where((p) => !p.archived && p.name.trim().toLowerCase() == name);
    _date = r.date ?? _date;
    _personId = named.length == 1 ? named.first.id : null;
    final owed = _personId != null && balanceOf(data.txs, _personId!) > 0;
    _type = !r.incoming
        ? TxType.personal
        : owed
        ? TxType.repaymentReceived
        : TxType.borrowed;
    _typeChosen = r.incoming ? owed : _personId == null;
  }

  @override
  void dispose() {
    for (final c in [_merchant, _amount, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _leave() async {
    if (await confirm(context, title: 'Leave without saving?', text: 'Your changes here will be lost.', yes: 'Leave', no: 'Keep editing') && mounted) {
      Navigator.pop(context);
    }
  }

  Future<void> _switchDirection() async {
    final incoming = await showSheet<bool>(
      context,
      title: 'What are you adding?',
      children: (context, _) => [
        OptionRow(label: 'Expense', sub: 'Money going out', icon: 'up', selected: !_type.incoming, onTap: () => Navigator.pop(context, false)),
        OptionRow(label: 'Money received', sub: 'Money coming in', icon: 'down', selected: _type.incoming, onTap: () => Navigator.pop(context, true)),
      ],
    );
    if (incoming == null || incoming == _type.incoming || !mounted) return;
    _typeChosen = true;
    final owed = _personId != null && balanceOf(Scope.read(context).txs, _personId!, exceptId: _old?.id) > 0;
    setState(
      () => _type = !incoming
          ? TxType.personal
          : owed
          ? TxType.repaymentReceived
          : TxType.borrowed,
    );
  }

  Future<void> _pickPerson() async {
    final id = await pickPerson(context, current: _personId);
    if (id != null && mounted) {
      setState(() {
        _personId = id;
        _error = null;
      });
    }
  }

  Future<void> _pickCategory() async {
    final c = await pickCategory(context, _category);
    if (c != null && mounted) setState(() => _category = c);
  }

  Future<void> _editSplit() async {
    final s = await editSplit(context, paise: parsePaise(_amount.text), current: _split);
    if (s != null && mounted) {
      setState(() {
        _split = s;
        _error = null;
      });
    }
  }

  Future<void> _pickDate() async {
    final last = DateTime.parse(Scope.today(context)), now = DateTime.parse(_date);
    final d = await showDatePicker(context: context, initialDate: now.isAfter(last) ? last : now, firstDate: DateTime(2000), lastDate: last);
    if (d != null && mounted) setState(() => _date = isoDate(d));
  }

  Future<void> _calculate() async {
    final v = await showCalculator(context, start: parsePaise(_amount.text));
    if (v != null && mounted) {
      setState(() => _refused = null);
      _amount.text = plain(v);
    }
  }

  String? _problem(int? paise) => paise == null
      ? 'Enter an amount above ₹0.'
      : _doubtful
      ? 'Check the amount above before saving.'
      : !_typeChosen
      ? 'Choose a payment type.'
      : _type.needsPerson && _personId == null
      ? 'Choose a person.'
      : _date.compareTo(Scope.today(context)) > 0
      ? 'Choose a date that is not in the future.'
      : null;

  Future<void> _save() async {
    if (_busy) return;
    final paise = parsePaise(_amount.text), problem = _problem(paise);
    setState(() => _error = problem);
    if (problem != null) return;
    _busy = true;
    if (!await signedIn(context) || !await _store(paise!)) _busy = false;
  }

  /// False when the user went back to the form.
  Future<bool> _store(int paise) async {
    final data = Scope.read(context), id = _old?.id ?? data.newId();
    final draft = Tx(
      id: id,
      type: _type,
      paise: paise,
      date: _date,
      personId: _type.needsPerson ? _personId : null,
      merchant: _type.needsPerson ? '' : _merchant.text.trim(),
      note: _note.text.trim(),
      createdAt: _old?.createdAt ?? DateTime.now().millisecondsSinceEpoch,
      category: _type == TxType.personal ? _category : '',
      billPaise: _old?.billPaise,
      billWays: _old?.billWays,
      subscriptionId: _type == TxType.personal ? _old?.subscriptionId : null,
      imported: _old?.imported ?? _receipt != null,
      reference: _old?.reference ?? _receipt?.reference ?? '',
    );
    if (_receipt != null) {
      final twin = samePayment(data.txs, draft, nameOf: (id) => data.person(id)?.name);
      if (twin != null && !await _confirmTwin(twin)) return false;
    }
    var entries = [draft];
    final splitting = _type == TxType.personal && _split.friends.isNotEmpty;
    if (splitting) {
      entries = splitBill(draft, friends: _split.friends, payer: _split.payer, newId: data.newId);
      if (entries.isEmpty) {
        setState(() => _error = 'That amount is too small to split.');
        return false;
      }
    }
    if (_type == TxType.repaymentReceived || _type == TxType.loanRepayment) {
      final room = repaymentRoom(data.txs, _type, _personId!, exceptId: id);
      if (paise > room) {
        if (!await _confirmSplit(paise, room, data.person(_personId)?.name ?? '')) return false;
        entries = splitOverpayment(draft, room, data.newId());
      }
    }
    if (_old != null) {
      if (!await _confirmFlips(
        [
          for (final t in data.txs)
            if (t.id != id) t,
          ...entries,
        ],
        'Save anyway',
        alreadyAsked: identical(entries.first, draft) ? null : draft.personId,
      )) {
        return false;
      }
    }
    if (!mounted) return false;
    final others = data.txs.where((t) => t.id != id), month = Scope.today(context).substring(0, 7);
    final alert = budgetAlert(before: spentIn(data.txs, month), after: spentIn(others.followedBy(entries), month), budget: data.budget);
    final saved = _old != null
        ? 'Changes saved'
        : splitting
        ? 'Split saved. Your share is ${rupees(entries.first.paise)}'
        : entries.length > 1
        ? 'Saved as two entries'
        : 'Saved';
    final old = _old, wish = data.wishes.where((w) => w.id == widget.wishId).firstOrNull;
    data.saveTxs(entries, removeWishId: widget.wishId);
    HapticFeedback.lightImpact();
    toast(
      context,
      [saved, ?alert].join('. '),
      // Wishlist has a button of its own above the dock.
      high: wish != null,
      undo: () => data.putBack(
        txs: [?old],
        without: [
          for (final t in entries)
            if (t.id != old?.id) t.id,
        ],
        wish: wish,
      ),
    );
    Navigator.pop(context);
    return true;
  }

  Future<bool> _confirmTwin(Tx twin) => confirm(
    context,
    title: 'You may have saved this already',
    text: 'This one looks the same:',
    yes: 'Save as a separate payment',
    no: 'Go back',
    extra: [IgnorePointer(child: TxRow(twin))],
  );

  Future<bool> _confirmSplit(int paise, int room, String name) {
    final received = _type == TxType.repaymentReceived, excess = received ? TxType.borrowed.label : TxType.lent.label, extra = rupees(paise - room);
    return confirm(
      context,
      title: 'That is $extra too much',
      text: room == 0
          ? '${received ? '$name does not owe you anything.' : 'You do not owe $name anything.'} You can save it as “$excess” instead.'
          : '${received ? '$name owes you' : 'You owe $name'} ${rupees(room)}. Splitting saves “${_type.label}” ${rupees(room)} and “$excess” $extra.',
      yes: room == 0 ? 'Save it as “$excess”' : 'Split it into two entries',
      no: 'Correct the amount',
    );
  }

  /// [alreadyAsked] is a person the split question has just covered.
  Future<bool> _confirmFlips(List<Tx> after, String yes, {String? alreadyAsked}) async {
    if (!mounted) return false;
    final data = Scope.read(context), changed = flips(data.txs, after).where((f) => f.personId != alreadyAsked);
    return changed.isEmpty ||
        await confirm(
          context,
          title: 'This changes who owes whom',
          yes: yes,
          extra: [
            for (final f in changed)
              RowTile(
                title: data.person(f.personId)?.name ?? '',
                sub: 'Now ${signed(f.before)}, ${standing(f.before).toLowerCase()}',
                amount: signed(f.after),
                amountSub: '${standing(f.after)} after',
              ),
          ],
        );
  }

  Future<void> _delete() async {
    if (_busy) return;
    final data = Scope.read(context), t = _old!, who = data.person(t.personId)?.name ?? t.merchant;
    final what = [t.type.label, rupees(t.paise), if (who.isNotEmpty) who, dayLabel(t.date, today: Scope.today(context))].join(', ');
    if (!await confirm(context, title: 'Delete this transaction?', text: '$what. This does not affect the actual payment.', yes: 'Delete', no: 'Keep it') ||
        !mounted) {
      return;
    }
    if (!await _confirmFlips([
          for (final x in data.txs)
            if (x.id != t.id) x,
        ], 'Delete anyway') ||
        !mounted) {
      return;
    }
    _busy = true;
    data.deleteTx(t.id);
    toast(context, 'Deleted', undo: () => data.putBack(txs: [t]));
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final data = Scope.of(context), person = data.person(_personId), incoming = _type.incoming, side = incoming ? 'Received from' : 'Paid to';
    final inline = InputDecoration(
      isDense: true,
      border: InputBorder.none,
      contentPadding: EdgeInsets.zero,
      hintStyle: type(18.5, weight: 600, color: hintOnCard),
    );
    final underline = BoxDecoration(
      border: Border(bottom: BorderSide(color: onCard(const Color(0xFF00766C)).withValues(alpha: .5))),
    );
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4);
    final arrow = AppIcon('right', size: 20, color: navy, stroke: 2);
    // Very large text needs the name on its own line.
    final stacked = MediaQuery.textScalerOf(context).scale(10) > 14;
    final sideLabel = ExcludeSemantics(child: Text('$side ', style: type(18.5, weight: 600)));
    final field = DecoratedBox(
      decoration: underline,
      child: _type.needsPerson && _typeChosen
          ? Pressable(
              onTap: _pickPerson,
              semanticLabel: '$side ${person?.name ?? 'someone. Choose person'}',
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                alignment: Alignment.centerLeft,
                child: Text(
                  person?.name ?? 'choose…',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: type(18.5, weight: 600, color: person == null ? hintOnCard : navy),
                ),
              ),
            )
          : Semantics(
              label: side,
              child: TextField(
                controller: _merchant,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                inputFormatters: [LengthLimitingTextInputFormatter(60)],
                style: type(18.5, weight: 600),
                decoration: inline.copyWith(hintText: 'shop or person', contentPadding: const EdgeInsets.symmetric(vertical: 13)),
              ),
            ),
    );
    return PopScope(
      canPop: _start == _now,
      onPopInvokedWithResult: (left, _) {
        if (!left) _leave();
      },
      child: AppPage(
        title: '${_old == null ? 'Add' : 'Edit'} ${incoming ? 'money received' : 'expense'}',
        onTitle: _switchDirection,
        bottom: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PillButton(label: _type == TxType.personal && _typeChosen ? 'Save expense' : 'Save', big: true, onTap: _save),
            if (_old != null) ...[const SizedBox(height: 12), PillButton(label: 'Delete', kind: PillKind.glass, big: true, onTap: _delete)],
          ],
        ),
        children: [
          GlassCard(
            main: true,
            padding: const EdgeInsets.fromLTRB(22, 14, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (stacked) ...[
                  sideLabel,
                  field,
                ] else
                  Row(
                    children: [
                      sideLabel,
                      Expanded(child: field),
                    ],
                  ),
                Row(
                  children: [
                    ExcludeSemantics(
                      child: Text('₹', textScaler: scaler, style: type(55, weight: 700, height: 1.15)),
                    ),
                    Expanded(
                      child: Semantics(
                        label: 'Amount in rupees',
                        child: MediaQuery(
                          data: MediaQuery.of(context).copyWith(textScaler: scaler),
                          child: LayoutBuilder(
                            builder: (context, box) {
                              final style = _amountStyle(box.maxWidth, scaler);
                              return TextField(
                                controller: _amount,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                inputFormatters: [AmountFormatter((m) => m == _refused ? null : setState(() => _refused = m))],
                                style: style,
                                decoration: inline.copyWith(
                                  hintText: '0',
                                  hintStyle: style.copyWith(color: hintOnCard),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                    IconAction('calc', label: 'Open calculator', size: 30, color: onCard(teal), onTap: _calculate),
                  ],
                ),
                if (_refused != null) Padding(padding: const EdgeInsets.only(right: 8), child: FieldWarning(_refused!)),
                Pressable(
                  onTap: _pickDate,
                  semanticLabel: 'Date, ${dayLabel(_date, today: Scope.today(context))}',
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          dayLabel(_date, today: Scope.today(context)),
                          style: type(16, color: onCard(muted)),
                        ),
                        const SizedBox(width: 6),
                        AppIcon('chev', size: 16, color: onCard(muted), stroke: 2),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_old?.imported ?? _receipt != null) const ImportedLine(),
          if (_receipt?.status == ReceiptStatus.unclear)
            const _Check('This receipt mentions something pending or failed. Check that the money was really paid before saving.'),
          if (_missing case final m?) _Check(m),
          if (_doubtful) _amountCheck(),
          const SectionTitle('Payment type'),
          SolidList(
            children: [
              for (final t in TxType.values)
                if (t.incoming == incoming)
                  OptionRow(
                    label: t.label,
                    icon: typeIcon(t),
                    selected: _typeChosen && t == _type,
                    onTap: () => setState(() {
                      _type = t;
                      _typeChosen = true;
                      _error = null;
                    }),
                  ),
            ],
          ),
          if (_type.needsPerson && _typeChosen) ...[
            const SizedBox(height: 12),
            SolidList(
              children: [
                RowTile(
                  leading: person == null ? const AppIcon('addp') : Avatar(person.name),
                  title: person?.name ?? 'Choose person',
                  sub: person != null
                      ? _standingNow(data.txs, person.id)
                      : _receipt?.party.isNotEmpty ?? false
                      ? 'The receipt says ${_receipt!.party}'
                      : 'Needed for loans',
                  end: AppIcon('right', size: 20, color: navy, stroke: 2),
                  onTap: _pickPerson,
                ),
              ],
            ),
          ],
          if (_type == TxType.personal && _typeChosen) ...[
            const SizedBox(height: 12),
            SolidList(
              children: [
                RowTile(leading: const AppIcon('tag'), title: _category, sub: 'Category', end: arrow, onTap: _pickCategory),
                if (_old == null)
                  RowTile(leading: const AppIcon('users'), title: 'Split with friends', sub: _splitNow(data.people), end: arrow, onTap: _editSplit),
              ],
            ),
          ],
          LabeledField(label: 'Note', hint: 'What was it for?', controller: _note, maxLength: 120, outlined: false),
          if (_error != null) FieldWarning(_error!),
        ],
      ),
    );
  }

  /// What the receipt did not say.
  String? get _missing {
    final r = _receipt;
    if (r == null) return null;
    final gaps = [if (r.paise == null) 'the amount', if (r.party.isEmpty) r.incoming ? 'who paid you' : 'who you paid', if (r.date == null) 'the date'];
    return gaps.isEmpty ? null : 'Could not read ${gaps.join(' or ')}. Please fill it in.';
  }

  Widget _amountCheck() {
    final likely = _receipt!.paise!, other = _receipt.otherPaise;
    final sign = other == null || plain(other) == '7${plain(likely)}';
    void settle(int paise) => setState(() {
      _amount.text = plain(paise);
      _doubtful = false;
      _error = null;
    });
    return _Check(
      'Check the amount. ${sign ? 'The ₹ sign was not clear, so a digit may be wrong.' : 'The receipt shows more than one.'}',
      children: [
        PillButton(label: 'It is ${rupees(likely)}', onTap: () => settle(likely)),
        if (other != null) PillButton(label: 'It is ${rupees(other)}', kind: PillKind.plain, onTap: () => settle(other)),
      ],
    );
  }

  /// Shrinks a long amount so all of it stays in view while typing. A doubtful
  /// one stands out.
  TextStyle _amountStyle(double width, TextScaler scaler) {
    TextStyle at(double size) => type(size, weight: 700, tight: -.035, height: 1.15, color: _doubtful ? redOnCard : navy);
    final painter = TextPainter(
      text: TextSpan(text: _amount.text, style: at(55)),
      textScaler: scaler,
      textDirection: TextDirection.ltr,
    )..layout();
    final fit = (width - 8) / painter.width; // room for the cursor
    painter.dispose();
    return at(fit < 1 ? 55 * fit : 55);
  }

  String _splitNow(List<Person> people) {
    final friends = people.where((p) => _split.friends.contains(p.id)), payer = friends.where((p) => p.id == _split.payer).firstOrNull;
    return friends.isEmpty ? 'Share the bill equally' : 'With ${joinNames(friends.map((p) => p.name))}${payer == null ? '' : '. ${payer.name} paid'}';
  }

  String _standingNow(List<Tx> txs, String id) {
    final b = balanceOf(txs, id, exceptId: _old?.id);
    return '${signed(b)} ${standing(b).toLowerCase()} ${_old == null ? 'now' : 'without this entry'}';
  }
}

/// Something about a receipt that the user should look at.
class _Check extends StatelessWidget {
  const _Check(this.text, {this.children = const []});
  final String text;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 16),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    decoration: BoxDecoration(
      color: dark ? mist : const Color(0xF0FBFDFE),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: teal, width: 1.5),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(liveRegion: true, child: Text(text, style: type(16))),
        for (final c in children) Padding(padding: const EdgeInsets.only(top: 10), child: c),
      ],
    ),
  );
}
