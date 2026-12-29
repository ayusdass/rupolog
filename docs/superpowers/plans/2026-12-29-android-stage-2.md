# Android Stage 2 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Add categories with a chart, a monthly budget, bill splitting, subscriptions and search to the Android app.

**Architecture:** As in stage 1. New rules are pure functions in `lib/ledger.dart`; `lib/store.dart` gains two record kinds; screens only draw and call them.

**Tech Stack:** Unchanged. No new packages.

**Spec:** `Product-Brief-v2.md` sections 02, 03 and 08. Behaviour and wording reference: `demo/index.html`.

## Global Constraints

Those of the stage 1 plan, and:

- Chart: one row per category, largest first, with amount, share of the month and a single-colour teal bar. No other charts.
- Red is allowed on the budget line only when over budget. At 80% use a warning icon and bold navy.
- Only the user's own share of a split counts as spending. Shares are equal; whoever paid takes the odd paise.
- Subscriptions record payments. They never pay anything.

## Review Focus

1. Records saved in stage 1 have none of the new fields: they load, and a purchase counts as Other (Task 1).
2. A subscription left for months, or on the 31st, adds each month exactly once, also after reopening (Tasks 1 and 4).
3. Editing or deleting an entry a subscription added does not bring it back (Task 4).
4. Splitting ₹0.02 three ways, or with someone who is then archived, never saves a zero or loses paise (Tasks 1 and 3).
5. Search text with symbols, two names, or an amount typed with a comma finds what a person expects (Task 5).

---

### Task 1: Rules and records

**Files:** Modify `lib/ledger.dart`, `lib/store.dart`, `firestore.rules`; tests `test/ledger_test.dart`, `test/store_test.dart`, `test/rules/rules.test.js`.

**Produces:**
```dart
const categories = ['Food', 'Groceries', 'Travel', 'Shopping', 'Bills', 'Health', 'Fun', 'Gifts', 'Other'];
// Tx gains: String category (''), int? billPaise, int? billWays, String? subscriptionId; and copyWith-free constructors.
class Subscription { final String id, name, next, category; final int paise, day; }
List<({String category, int paise})> byCategory(Iterable<Tx> txs, String month);
({int each, int payer}) equalShares(int paise, int ways);
List<Tx> splitBill(Tx draft, {required List<String> friends, required String? payer, required String Function() newId});
String nextMonthly(String date, int day);
({List<Tx> entries, Subscription subscription}) dueEntries(Subscription s, String today, int createdAt);
enum BudgetLevel { fine, close, over }
BudgetLevel budgetLevel(int spent, int budget);
String? budgetAlert({required int before, required int after, required int budget});
List<Tx> search(Iterable<Tx> txs, String query, {required String? Function(String id) nameOf, required String today});
// AppData gains: int get budget; void saveBudget(int paise); List<Subscription> get subscriptions;
// void saveSubscription(Subscription s); void deleteSubscription(String id); int addDueSubscriptions(String today);
```

- [ ] Failing tests with the brief's figures: ₹1,000 three ways gives 33333 each and 33334 to the payer; ₹900 paid by Kabir gives `personal 30000` and `borrowed 30000` from Kabir; 31 Dec → 31 Jan → 28 Feb → 31 Mar; three missed months give three entries with IDs `<subscription>_<date>`; 80% and 100% alerts fire only when crossed; a record without the new fields reads as category Other.
- [ ] Rules tests: the owner can save a budget and a subscription; another account cannot; an unknown category, a day of 32 and a negative budget are refused.
- [ ] Implement, run, commit `feat: rules and records for stage 2`.

### Task 2: Categories, chart and budget

**Files:** Modify `lib/screens/common.dart`, `expenses.dart`, `entry_form.dart`, `transaction.dart`, `wishlist.dart`, `lib/icons.dart`, `lib/look.dart`; test `test/screens/budget_test.dart`.

- [ ] Failing tests: December shows Shopping ₹3,200 26% first and eight rows; choosing Food saves it; a wishlist purchase starts as Shopping; with ₹15,000 the card says `Close to budget: ₹2,550 left of ₹15,000`; another ₹2,600 says `Over your ₹15,000 budget by ₹50` and shows the message; another month shows no budget line; the budget can be changed and removed.
- [ ] Implement, run, commit `feat: categories, chart and budget`.

### Task 3: Bill splitting

**Files:** Create `lib/screens/split.dart`; modify `entry_form.dart`, `transaction.dart`; test `test/screens/split_test.dart`.

- [ ] Failing tests: ₹1,000 with Rahul and Priya saves three entries totalling ₹1,000 and raises spending by ₹333.34; ₹900 when Kabir paid saves two entries; a new friend can be added from the panel; changing to Money lent drops the split; an edit offers no split and keeps the bill details; ₹0.02 three ways says `That amount is too small to split.`
- [ ] Implement, run, commit `feat: split a bill`.

### Task 4: Subscriptions

**Files:** Create `lib/screens/subscriptions.dart`; modify `lib/app.dart`, `expenses.dart`, `transaction.dart`; test `test/screens/subscriptions_test.dart`.

- [ ] Failing tests: the monthly total and next dates show; a past date is refused; opening the app after the due date adds it once and reopening adds nothing; returning to the app the next day adds what is due; removing one keeps past entries; an added entry that was edited or deleted stays that way.
- [ ] Implement, run, commit `feat: subscriptions`.

### Task 5: Search

**Files:** Modify `lib/screens/activity.dart`; test `test/screens/search_test.dart`.

- [ ] Failing tests: `rahul` finds 2, `rahul repayment` 1, `₹2,450` and `2450` 1, `26 dec` 1, `zzz` shows `Nothing found`; opening a result and going back keeps the search; changing tab clears it.
- [ ] Implement, run, commit `feat: search activity`.

### Task 6: Whole app on Android

- [ ] Extend `integration_test/app_test.dart` with a split, a budget and an overdue subscription; run it on the virtual phone. Take pictures of the new screens, also at 200% text. Write `docs/stage-2-check.md`. Independent review, one fix pass, commit.
