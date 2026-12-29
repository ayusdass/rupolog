# Android Stage 1 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A working Android app, installed from a debug APK, with the approved screens, the full lending ledger, editing, the calculator and the Wishlist, using test data.

**Architecture:** Pure Dart files hold every money rule and are tested without a phone. One store class reads and writes Firestore under the signed-in user and feeds the screens through a `ChangeNotifier`. Screens only draw and call those two layers.

**Tech Stack:** Flutter (current stable, Android target, iOS folder kept), `firebase_core`, `firebase_auth`, `cloud_firestore`, `intl`; dev: `flutter_test`, `integration_test`, `fake_cloud_firestore`; Firebase Local Emulator Suite. Exact versions are whatever resolves on the build day and are pinned by `pubspec.lock`.

**Spec:** `Product-Brief-v2.md`. Behaviour and wording reference: `demo/index.html`. Images: `design/01-Home.png`, `design/02-Add-and-Contact.png`.

## Global Constraints

- Money is a positive integer in paise. Dates are local calendar strings, `YYYY-MM-DD`. Never store a double or a timestamp for either.
- Format with Indian digit grouping; show paise only when they are not zero. Outstanding balances use `+` and `−` (U+2212); history amounts are unsigned.
- Colors: mist `#F4F7FA`, navy `#10233D`, teal `#00766C`; red `#B3261E` only for warnings and errors. Light appearance only. Font: Inter, bundled.
- Touch targets at least 48 dp. Press scale 0.98 over 110 ms; transitions 240 ms; no motion when system animations are off.
- English only. No private data in logs. No secrets in source; no real Firebase project in this stage (project ID `demo-expense`).
- Placeholder app ID `dev.placeholder.expensetracker`, set in one place, to be replaced before stage 5.
- Not in this stage: categories, budget, splitting, subscriptions, search (stage 2); contacts, reminders, UPI ID, app lock (stage 3); receipts (stage 4); real sign-in (stage 5). Do not show buttons for them, including Remind.

## Review Focus

1. Saving with no connection: a Firestore write's future does not complete offline, so the screen must not wait for it. The entry appears at once (Task 3).
2. Tapping Save twice quickly saves one entry (Task 7).
3. A very long name or a ₹99,99,99,999 amount at 200% text size does not overflow (Task 5).
4. A device clock past midnight while the form is open: a date chosen earlier stays, and tomorrow is still refused (Task 7).
5. Editing an entry whose person was later archived still shows and keeps that person (Task 7).

## File Structure

| File | Responsibility |
|---|---|
| `lib/money.dart` | parse, format, calculator, number-only input |
| `lib/ledger.dart` | models, balances, spending, loans, overpayment and flip rules |
| `lib/store.dart` | Firestore reads and writes, `AppData` notifier |
| `lib/look.dart` | colors, text styles, glass card, wave, dock, press feedback |
| `lib/screens/*.dart` | `home`, `activity`, `expenses`, `people`, `person`, `transaction`, `entry_form`, `calculator`, `wishlist` |
| `lib/main.dart` | startup, emulator connection, navigation shell |
| `firestore.rules`, `firebase.json` | account isolation, emulator ports |
| `test/`, `integration_test/` | one test file per lib file, one full flow |

---

### Task 1: Project and money rules

**Files:** Create the Flutter project, `lib/money.dart`, `test/money_test.dart`, `README.md`, `.gitignore`.

**Interfaces:** Produces
```dart
int? parsePaise(String text);            // null when not a valid amount above zero
String rupees(int paise);                // ₹1,23,456.05
String signed(int paise);                // +₹600, −₹250, ₹0
int? calculate(String expression);       // paise; null for ÷0, empty or malformed
class AmountFormatter extends TextInputFormatter { AmountFormatter(this.onRefused); final void Function(String message) onRefused; }
```

- [ ] **Step 1:** Run `git init`, then `flutter create --org dev.placeholder --project-name expensetracker --platforms android,ios .` and commit the brief, designs, demo and plan with it.
- [ ] **Step 2: Write the failing tests**
```dart
expect(rupees(12345605), '₹1,23,456.05'); expect(rupees(60000), '₹600');
expect(signed(-25000), '−₹250'); expect(signed(0), '₹0');
expect(parsePaise('1,200'), 120000); expect(parsePaise('.5'), 50);
for (final bad in ['', '0', 'abc', '12.345', '1.2.3']) expect(parsePaise(bad), isNull);
expect(calculate('120+45.50+80'), 24550); expect(calculate('3*40+10/4'), 12250);
expect(calculate('0.1+0.2'), 30); expect(calculate('100/3'), 3333);
expect(calculate('5/0'), isNull); expect(calculate('7+'), 700); expect(calculate('5-9'), -400);
```
Formatter tests: typing `250a` keeps `250` and reports `Only numbers are allowed.`; `250.555` keeps the old text and reports `Use one decimal point, with up to two digits after it.`; a tenth whole digit reports `That amount is too large.`
- [ ] **Step 3:** Run `flutter test test/money_test.dart`. Expected: FAIL, functions not defined.
- [ ] **Step 4:** Implement. Evaluate × and ÷ first, left to right, and round once at the end to the nearest paisa.
- [ ] **Step 5:** Run the test again. Expected: PASS. Commit `feat: money rules`.

### Task 2: Ledger

**Files:** Create `lib/ledger.dart`, `test/ledger_test.dart`.

**Interfaces:** Produces
```dart
enum TxType { personal, lent, loanRepayment, borrowed, repaymentReceived }
class Tx { final String id; final TxType type; final int paise; final String date; final String? personId; final String merchant, note; final int createdAt; }
class Person { final String id, name, phone; final bool archived; }
class Wish { final String id, name; final int paise; }
int balanceOf(Iterable<Tx> txs, String personId, {String? exceptId});
int spentIn(Iterable<Tx> txs, String month);                       // month 'YYYY-MM'
({int receive, int pay}) totals(Iterable<Tx> txs);
List<Tx> newestFirst(Iterable<Tx> txs);                            // date, then createdAt
List<({Tx loan, int left})> openLoans(Iterable<Tx> txs, String personId);
int repaymentRoom(Iterable<Tx> txs, TxType type, String personId, {String? exceptId});
List<Tx> splitOverpayment(Tx draft, int room, String excessId);
List<({String personId, int before, int after})> flips(Iterable<Tx> before, Iterable<Tx> after);
```

- [ ] **Step 1: Write the failing tests** using the brief's section 08 figures:
  - Lend Rahul ₹1,000 on 5 Dec, receive ₹400 on 10 Dec, borrow ₹250 from Priya, lend Kabir ₹900: balances `60000`, `-25000`, `90000`; totals `(receive: 150000, pay: -25000)`; spending `0`.
  - Change Rahul's loan to ₹1,200 on 6 Dec: balance `80000`, receive `170000`, `openLoans` is one loan dated `2026-12-06` with `80000` left.
  - Repay Priya ₹250: balance `0`.
  - Two people named Rahul with different IDs keep separate balances.
  - Lend ₹1,000 then borrow ₹400: `openLoans` leaves `60000`. Two loans of ₹500 and ₹400 with ₹600 repaid leave only `30000` on the second.
  - `repaymentRoom` for ₹700 against ₹600 is `60000`; `splitOverpayment` gives `repaymentReceived 60000` and `borrowed 10000`. With room `0` it gives one `borrowed` entry. For `loanRepayment` the excess is `lent`.
  - Deleting Rahul's loan reports a flip from `60000` to `-40000`; an edit from `60000` to `10000` reports none.
  - Moving a ₹600 purchase from December to November as ₹650 changes both months.
- [ ] **Step 2:** Run `flutter test test/ledger_test.dart`. Expected: FAIL.
- [ ] **Step 3:** Implement. `openLoans` clears oldest loans with `max(0, received + borrowed − loanRepayments)`.
- [ ] **Step 4:** Run again. Expected: PASS. Commit `feat: ledger rules`.

### Task 3: Store and account isolation

**Files:** Create `lib/store.dart`, `lib/main.dart`, `firestore.rules`, `firebase.json`, `test/store_test.dart`, `test/rules/` (Node test using `@firebase/rules-unit-testing`).

**Interfaces:** Consumes Task 2 models. Produces
```dart
class AppData extends ChangeNotifier {
  AppData(FirebaseFirestore db, String uid);
  List<Tx> get txs; List<Person> get people; List<Wish> get wishes; bool get loaded; Object? get error;
  String newId();
  void saveTxs(List<Tx> txs, {String? removeWishId});  // one batch, original IDs overwritten
  void deleteTx(String id);
  void savePerson(Person p); void saveWish(Wish w); void deleteWish(String id);
}
```
Records live at `users/{uid}/transactions|people|wishes/{id}`.

- [ ] **Step 1: Write the failing tests** with `fake_cloud_firestore`: a saved entry reads back equal; saving the same ID twice leaves one document; `saveTxs` with two entries and a wish ID writes both and removes the wish; data for `uid` A never appears for B.
- [ ] **Step 2: Write the rules test:** A can read and write `users/A/**`; A is refused on `users/B/**`; a signed-out client is refused everywhere; a negative or non-integer `paise` is refused.
- [ ] **Step 3:** Run `flutter test test/store_test.dart` and `firebase emulators:exec --project demo-expense "npm --prefix test/rules test"`. Expected: FAIL.
- [ ] **Step 4:** Implement. Writes are not awaited by callers; a rejected write sets `error`, which the shell shows as a red message. Debug builds sign in to the Auth emulator at `10.0.2.2` with one fixed test account; release builds stop with a clear message, because no real project exists yet.
- [ ] **Step 5:** Run both again. Expected: PASS. Commit `feat: store and security rules`.

### Task 4: The approved look

**Files:** Create `lib/look.dart`, `assets/fonts/Inter-*.ttf` with its license, `test/look_test.dart`.

**Interfaces:** Produces `GlassCard({child})`, `WavePainter`, `SolidList({children})`, `Pressable({onTap, child, semanticLabel})`, `PillButton`, `FieldWarning(text)`, `Dock({index, onTab, onAdd})`.

- [ ] **Step 1: Write the failing tests:** `Dock` shows Home, Activity, People, Wishlist and a button labelled `Add transaction`; the selected tab is announced as selected; `Pressable` scales to 0.98 while held and does not animate when `MediaQuery.disableAnimations` is true.
- [ ] **Step 2:** Run `flutter test test/look_test.dart`. Expected: FAIL.
- [ ] **Step 3:** Implement. Take sizes, radii, gradients and the wave path from the demo's CSS and `WAVE` drawing; draw the wave with `CustomPainter`.
- [ ] **Step 4:** Run again. Expected: PASS. Commit `feat: approved design kit`.

### Task 5: Home, Activity and Personal expenses

**Files:** Create `lib/screens/home.dart`, `activity.dart`, `expenses.dart`, `transaction.dart`; tests alongside in `test/screens/`.

**Interfaces:** Consumes `AppData`, ledger functions, `look.dart`. Produces `TxRow(tx, {inPerson})`, `SpendingCard(month, onPick)`, and the month sheet.

- [ ] **Step 1: Write the failing widget tests** with the demo's December sample data (spending ₹12,450):
  - Home shows `₹12,450`, `+₹1,500`, `−₹250` and five recent rows, first `Book Nook`, last `Rahul`. Choosing November shows `Spent in Nov` and `₹7,920` while the recent rows and balances stay the same.
  - See all opens Activity, which lists every entry under month headings.
  - Personal expenses lists only that month's purchases and has Add purchase.
  - A row opens the transaction with its type, note, person and Edit.
  - Empty account: `No transactions yet. Tap + to add your first.`
  - A 60-character name with `₹99,99,99,999` at 200% text on a 360 dp screen has no overflow.
- [ ] **Step 2:** Run `flutter test test/screens`. Expected: FAIL. **Step 3:** Implement. **Step 4:** Run again. Expected: PASS. Commit `feat: home, activity and expenses`.

### Task 6: People

**Files:** Create `lib/screens/people.dart`, `person.dart`; tests alongside.

- [ ] **Step 1: Write the failing widget tests:** People lists settled and unsettled people; two Rahuls each show `Number ending 1001` and `Number ending 2004`; adding with an empty name shows `Enter a name.`; the contact screen shows `Rahul owes you`, `+₹600` and dated history; Record payment is off when settled and otherwise opens the form with `repaymentReceived` or `loanRepayment`; Archive is off while there is a balance, then moves the person under Archived, where they can be restored.
- [ ] **Step 2:** Run. Expected: FAIL. **Step 3:** Implement. **Step 4:** Run. Expected: PASS. Commit `feat: people`.

### Task 7: Add and edit

**Files:** Create `lib/screens/entry_form.dart`; test alongside.

**Interfaces:** Produces `EntryForm({Tx? existing, TxType? type, String? personId, int? paise, String? note, String? wishId})`.

- [ ] **Step 1: Write the failing widget tests:**
  - Opens as Add expense with Personal expense chosen; the title switches to Add money received, showing Money borrowed and Repayment received. The button reads Save expense only for a personal expense.
  - Missing person: `Choose a person.` Missing amount: `Enter an amount above ₹0.` Tomorrow: `Choose a date that is not in the future.`
  - ₹700 against ₹600 offers the split; accepting saves two entries, correcting saves none.
  - Editing keeps the ID and entry count; an entry for an archived person keeps that person.
  - A change that flips a balance shows before and after, and cancelling changes nothing.
  - Delete names the amount, person and date, then removes the entry.
  - Leaving with changes asks `Leave without saving?`, including with Android's back gesture.
  - Two quick taps on Save make one entry. A date chosen before midnight stays after the clock passes midnight.
- [ ] **Step 2:** Run. Expected: FAIL. **Step 3:** Implement. Checks run in this order: fields, overpayment, flip. **Step 4:** Run. Expected: PASS. Commit `feat: add, edit and delete`.

### Task 8: Calculator

**Files:** Create `lib/screens/calculator.dart`; modify `entry_form.dart`; test alongside.

**Interfaces:** Produces `Future<int?> showCalculator(BuildContext context, {int? start})`, returning paise or null on Cancel.

- [ ] **Step 1: Write the failing widget tests:** keys `120+45.50+80` show `₹245.50`, and Use fills the amount; starting from ₹100, `+20` shows `₹120`; a digit after `=` starts a new number; dividing by zero shows `You cannot divide by zero.` with Use off; Cancel keeps the earlier amount.
- [ ] **Step 2:** Run. Expected: FAIL. **Step 3:** Implement. **Step 4:** Run. Expected: PASS. Commit `feat: calculator`.

### Task 9: Wishlist

**Files:** Create `lib/screens/wishlist.dart`; test alongside.

- [ ] **Step 1: Write the failing widget tests:** Jeans ₹1,999 and Backpack ₹2,499 show `₹4,498` and leave spending unchanged; a letter in the price shows `Only numbers are allowed.`; I bought it opens the form with ₹1,999 and the note Jeans; leaving keeps the item; saving ₹1,800 adds ₹1,800 of spending and removes the item in the same batch.
- [ ] **Step 2:** Run. Expected: FAIL. **Step 3:** Implement. **Step 4:** Run. Expected: PASS. Commit `feat: wishlist`.

### Task 10: Whole app on Android

**Files:** Create `integration_test/app_test.dart`, `docs/stage-1-check.md`; finish `README.md`.

- [ ] **Step 1:** Write one integration test that performs the brief's section 08 steps for this stage from an empty account, restarts the app and finds the same balances.
- [ ] **Step 2:** Start the Android emulator and Firebase emulators, then run `flutter test integration_test`. Expected: PASS.
- [ ] **Step 3:** Turn on airplane mode, add an entry, confirm it appears at once, reconnect, and confirm one copy in the emulator's database.
- [ ] **Step 4:** Take screenshots of Home, Add expense and the contact screen; put each beside the original image and the demo in `docs/stage-1-check.md`, listing every difference. Repeat at 200% text and with animations off.
- [ ] **Step 5:** Run `flutter analyze` and `flutter test`. Expected: no issues, all pass. Build with `flutter build apk --debug`.
- [ ] **Step 6:** Record in `docs/stage-1-check.md` what was checked on the emulator, on a real phone, and not at all. Commit `docs: stage 1 checks`.

A debug APK from this stage reaches its database only through this Mac's emulators, so it is for trying on the virtual phone. The first APK for friends comes in stage 6, after real sign-in exists.
