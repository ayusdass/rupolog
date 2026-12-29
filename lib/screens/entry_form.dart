import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../ledger.dart';
import '../look.dart';
import '../money.dart';
import 'calculator.dart';
import 'common.dart';
import 'people.dart';
import 'split.dart';
import 'transaction.dart';

/// Opens the form. Returns true when [existing] was deleted.
Future<bool?> openEntry(BuildContext context, {Tx? existing, TxType? type, String? personId, int? paise, String? note, String? category, String? wishId}) =>
    openPage<bool>(context, EntryForm(existing: existing, type: type, personId: personId, paise: paise, note: note, category: category, wishId: wishId));

class EntryForm extends StatefulWidget {
  const EntryForm({super.key, this.existing, this.type, this.personId, this.paise, this.note, this.category, this.wishId});
  final Tx? existing;
  final TxType? type;
  final String? personId, note, category, wishId;
  final int? paise;

  @override
  State<EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends State<EntryForm> {
  late final Tx? _old = widget.existing;
  late var _type = _old?.type ?? widget.type ?? TxType.personal;
  late var _personId = _old?.personId ?? widget.personId;
  late final _merchant = TextEditingController(text: _old?.merchant);
  late final _amount = TextEditingController(
    text: switch (_old?.paise ?? widget.paise) {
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
  Object? _start;

  Object get _now => (_type, _amount.text, _date, _personId, _merchant.text, _note.text, _category, _split.friends.join(' '), _split.payer);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_start != null) return;
    _date = _old?.date ?? Scope.today(context);
    _start = _now;
    for (final c in [_merchant, _amount, _note]) {
      c.addListener(() => setState(() => _error = null));
    }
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
    if (!await _store(paise!)) _busy = false;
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
    );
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
    data.saveTxs(entries, removeWishId: widget.wishId);
    toast(context, [saved, ?alert].join('. '));
    Navigator.pop(context);
    return true;
  }

  Future<bool> _confirmSplit(int paise, int room, String name) {
    final received = _type == TxType.repaymentReceived, excess = received ? TxType.borrowed.label : TxType.lent.label, extra = rupees(paise - room);
    return confirm(
      context,
      title: 'That is $extra too much',
      text: room == 0
          ? '${received ? '$name does not owe you anything.' : 'You do not owe $name anything.'} You can save it as $excess instead.'
          : '${received ? '$name owes you' : 'You owe $name'} ${rupees(room)}. Splitting saves ${_type.label} ${rupees(room)}, and $excess $extra.',
      yes: room == 0 ? 'Save it as $excess' : 'Split it into two entries',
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
    toast(context, 'Deleted');
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final data = Scope.of(context), person = data.person(_personId), incoming = _type.incoming, side = incoming ? 'Received from' : 'Paid to';
    final inline = InputDecoration(
      isDense: true,
      border: InputBorder.none,
      contentPadding: EdgeInsets.zero,
      hintStyle: type(18.5, weight: 600, color: const Color(0xFF5F7283)),
    );
    const underline = BoxDecoration(
      border: Border(bottom: BorderSide(color: Color(0x8000766C))),
    );
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4);
    const arrow = AppIcon('right', size: 20, color: navy, stroke: 2);
    // Very large text needs the name on its own line.
    final stacked = MediaQuery.textScalerOf(context).scale(10) > 14;
    final sideLabel = ExcludeSemantics(child: Text('$side ', style: type(18.5, weight: 600)));
    final field = DecoratedBox(
      decoration: underline,
      child: _type.needsPerson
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
                  style: type(18.5, weight: 600, color: person == null ? const Color(0xFF5F7283) : navy),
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
            PillButton(label: _type == TxType.personal ? 'Save expense' : 'Save', big: true, onTap: _save),
            if (_old != null) ...[const SizedBox(height: 12), PillButton(label: 'Delete', kind: PillKind.glass, big: true, onTap: _delete)],
          ],
        ),
        children: [
          GlassCard(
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
                                  hintStyle: style.copyWith(color: const Color(0xFF5F7283)),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                    IconAction('calc', label: 'Open calculator', size: 30, onTap: _calculate),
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
                          style: type(16, color: muted),
                        ),
                        const SizedBox(width: 6),
                        const AppIcon('chev', size: 16, color: muted, stroke: 2),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SectionTitle('Payment type'),
          SolidList(
            children: [
              for (final t in TxType.values)
                if (t.incoming == incoming)
                  OptionRow(
                    label: t.label,
                    icon: typeIcon(t),
                    selected: t == _type,
                    onTap: () => setState(() {
                      _type = t;
                      _error = null;
                    }),
                  ),
            ],
          ),
          if (_type.needsPerson) ...[
            const SizedBox(height: 12),
            SolidList(
              children: [
                RowTile(
                  leading: person == null ? const AppIcon('addp') : Avatar(person.name),
                  title: person?.name ?? 'Choose person',
                  sub: person == null ? 'Needed for lending and borrowing' : _standingNow(data.txs, person.id),
                  end: const AppIcon('right', size: 20, color: navy, stroke: 2),
                  onTap: _pickPerson,
                ),
              ],
            ),
          ],
          if (_type == TxType.personal) ...[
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

  /// Shrinks a long amount so all of it stays in view while typing.
  TextStyle _amountStyle(double width, TextScaler scaler) {
    TextStyle at(double size) => type(size, weight: 700, tight: -.035, height: 1.15);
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
