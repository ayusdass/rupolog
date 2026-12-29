import 'package:expensetracker/ledger.dart';

const today = '2026-12-29';
var _i = 0;
Tx _t(TxType type, num rupees, String date, {String? who, String shop = '', String note = ''}) {
  _i++;
  return Tx(
    id: 't$_i',
    type: type,
    paise: (rupees * 100).round(),
    date: date,
    personId: who,
    merchant: shop,
    note: note,
    category: type == TxType.personal ? _categories[shop]! : '',
    createdAt: _i,
  );
}

const _categories = {
  'Electricity bill': 'Bills',
  'Green Basket': 'Groceries',
  'Train tickets': 'Travel',
  'Metro card': 'Travel',
  'Shoe Street': 'Shopping',
  'City Pharmacy': 'Health',
  'Star Cinema': 'Fun',
  'Corner Cafe': 'Food',
  'Book Nook': 'Gifts',
};

/// The same sample records as the approved demo.
final sampleTxs = [
  _t(TxType.personal, 1980, '2026-11-04', shop: 'Electricity bill'),
  _t(TxType.personal, 2340, '2026-11-11', shop: 'Green Basket', note: 'Groceries'),
  _t(TxType.lent, 300, '2026-11-15', who: 'neha'),
  _t(TxType.lent, 500, '2026-11-20', who: 'kabir', note: 'Concert ticket'),
  _t(TxType.personal, 3600, '2026-11-22', shop: 'Train tickets'),
  _t(TxType.repaymentReceived, 300, '2026-11-28', who: 'neha'),
  _t(TxType.lent, 400, '2026-12-02', who: 'kabir', note: 'Cab share'),
  _t(TxType.personal, 2150, '2026-12-02', shop: 'Electricity bill'),
  _t(TxType.personal, 500, '2026-12-03', shop: 'Metro card'),
  _t(TxType.lent, 1000, '2026-12-05', who: 'rahul'),
  _t(TxType.personal, 3200, '2026-12-07', shop: 'Shoe Street', note: 'Running shoes'),
  _t(TxType.borrowed, 250, '2026-12-08', who: 'priya'),
  _t(TxType.personal, 640.5, '2026-12-09', shop: 'City Pharmacy'),
  _t(TxType.repaymentReceived, 400, '2026-12-10', who: 'rahul'),
  _t(TxType.personal, 1859.5, '2026-12-14', shop: 'Green Basket', note: 'Groceries'),
  _t(TxType.personal, 900, '2026-12-18', shop: 'Star Cinema', note: 'Movie night'),
  _t(TxType.personal, 750, '2026-12-21', shop: 'Corner Cafe', note: 'Dinner'),
  _t(TxType.personal, 2450, '2026-12-26', shop: 'Book Nook', note: 'Gifts'),
];

const samplePeople = [
  Person(id: 'rahul', name: 'Rahul', phone: '98555 01001'),
  Person(id: 'priya', name: 'Priya', phone: '98555 01002'),
  Person(id: 'kabir', name: 'Kabir', phone: ''),
  Person(id: 'neha', name: 'Neha', phone: '98555 01004'),
];

const sampleWishes = [Wish(id: 'w1', name: 'Jeans', paise: 199900), Wish(id: 'w2', name: 'Backpack', paise: 249900)];
