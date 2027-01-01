import 'dart:convert';
import 'dart:io';

import 'package:expensetracker/copy.dart';
import 'package:expensetracker/ledger.dart';
import 'package:expensetracker/report.dart';
import 'package:expensetracker/store.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

Tx tx(String id, TxType type, int paise, String date, {String? who, String shop = '', String category = ''}) =>
    Tx(id: id, type: type, paise: paise, date: date, personId: who, merchant: shop, category: category, createdAt: 1);

Future<Report> report(List<Tx> txs, {int budget = 0}) async {
  final data = AppData(FakeFirebaseFirestore(), 'A')
    ..saveTxs(txs)
    ..savePerson(const Person(id: 'r', name: 'রাহুল'));
  if (budget > 0) data.saveBudget(budget);
  await pumpEventQueue();
  addTearDown(data.dispose);
  return Report(data, '2027-01', today: '2027-01-31');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final month = [
    tx('a', TxType.personal, 84500, '2027-01-05', shop: 'Shoe Street', category: 'Shopping'),
    tx('b', TxType.personal, 40050, '2027-01-02', shop: '=Basket', category: 'Groceries'),
    tx('c', TxType.lent, 150000, '2027-01-03', who: 'r'),
    tx('d', TxType.repaymentReceived, 50000, '2027-01-09', who: 'r'),
    tx('e', TxType.personal, 99900, '2026-12-31', shop: 'Last year'),
  ];

  test('has only its own month, the oldest first', () async {
    final r = await report(month, budget: 100000);
    expect((r.name, r.file, r.spent, r.left), ('January 2027', 'Rupolog-January-2027', 124550, '₹245.50 over'));
    expect(r.expenses.map((t) => t.id), ['b', 'a']);
    expect(r.loans.map((l) => (l.$1.id, l.$2)), [('c', 'রাহুল'), ('d', 'রাহুল')]);
  });

  test('as a spreadsheet', () async {
    final lines = monthCsv(await report(month, budget: 100000)).split('\r\n');
    expect(lines, containsAllInOrder(['Total spent,1245.50', 'Monthly budget,1000', 'Shopping,845', 'Groceries,400.50']));
    expect(lines, containsAllInOrder(["2027-01-02,'=Basket,Groceries,,400.50", '2027-01-05,Shoe Street,Shopping,,845']));
    expect(lines, containsAllInOrder(['2027-01-03,রাহুল,Gave loan,,-1500', '2027-01-09,রাহুল,Got back,,500']));
    expect(lines.join(), isNot(contains('Last year')));
  });

  testWidgets('as a PDF, with as many pages as it needs', (t) async {
    Future<String> pdf(List<Tx> txs) async {
      final bytes = await reportPdf(await report(txs));
      // Every part is where the table at the end says.
      final s = latin1.decode(bytes), table = int.parse(RegExp(r'startxref\n(\d+)').firstMatch(s)![1]!);
      expect(s.substring(table, table + 4), 'xref');
      final starts = RegExp(r'(\d{10}) 00000 n').allMatches(s.substring(table)).map((m) => int.parse(m[1]!)).toList();
      for (final (i, at) in starts.indexed) {
        expect(s.substring(at), startsWith('${i + 1} 0 obj'));
      }
      final picture = RegExp(r'/Width (\d+)/Height (\d+).*?/Length (\d+)>>\nstream\n').firstMatch(s)!;
      final raw = zlib.decode(bytes.sublist(picture.end, picture.end + int.parse(picture[3]!)));
      expect(raw.length, int.parse(picture[1]!) * int.parse(picture[2]!) * 3);
      return s;
    }

    await t.runAsync(() async {
      expect(await pdf(month), contains('/Count 1/'));
      final many = [for (var i = 0; i < 60; i++) tx('$i', TxType.personal, 100 + i, '2027-01-10', shop: 'Shop $i')];
      expect(await pdf(many), contains('/Count 3/'));
    });
  });
}
