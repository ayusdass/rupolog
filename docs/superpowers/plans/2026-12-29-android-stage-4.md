# Android Stage 4 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Share a payment screenshot or payment text to the app, have it fill in Add expense, check it, and save once.

**Architecture:** Android hands the shared picture or text to the app. Google's on-device text reader turns a picture into lines with positions. `lib/receipt.dart`, a set of pure functions, turns those lines into an amount, name, date, direction and transaction number. The existing form shows the result.

**Tech Stack:** Adds `google_mlkit_text_recognition` with its Latin model built into the app, so pictures are never uploaded.

**Spec:** `Product-Brief-v2.md` sections 04, 06 and 08.

## What seven real receipts showed

Read on Android with the real text reader on 29 December 2026, from PhonePe, Paytm and a third UPI app.

- The reader never recognises ₹. It becomes 7 (₹500 → `7500`) or disappears (₹236 → `236`).
- Counting the shapes drawn tells these apart: as many shapes as characters means the first character is ₹; one more means ₹ was dropped.
- Paytm also writes the amount in words, which settles it.
- A green tick beside the amount can be read as another digit (`7909.448`).
- "Setup Successfully" for automatic payments is not a payment.
- Dates look like `08:27 am on 13 Oct 2026`, `23 Sept 2026` and `28 Dec '26, 11:58 pm`.
- Rewards ("1,000 monies earned") and phone, card and transaction numbers are not the amount.

No failed or pending receipt was available, so those rules use the usual wording and are unproven on real pictures.

## Global Constraints

Those of the earlier plans, and:

- Real receipts, names and numbers never enter the project. Test samples keep the layout and the reader's mistakes, with made-up names and numbers.
- A picture is deleted from the app as soon as it has been read, also when reading fails.
- Unless ₹ or the words confirm it, the user confirms the amount before saving. The likelier reading comes first.
- Nothing is saved without the user pressing Save.

## Review Focus

1. A receipt shared while the app is locked, closed, or already showing a half-filled form (Task 2).
2. The same receipt shared twice, and two real payments of the same amount on one day (Task 2).
3. An amount that really starts with 7, such as ₹750 (Task 1).
4. A picture that is not a receipt, is huge, or cannot be opened (Tasks 1 and 2).
5. A failed, pending or set-up receipt must never become a saved payment (Tasks 1 and 2).

---

### Task 1: Reading a receipt

**Files:** Create `lib/receipt.dart`, `test/receipt_test.dart`, `test/receipts.dart`.

**Produces:**
```dart
class ReceiptLine { final String text; final double left, top, right, bottom; final int? shapes; }
enum ReceiptStatus { paid, failed, pending, setUp }
class Receipt { final ReceiptStatus status; final bool incoming; final String party, reference; final int? paise, otherPaise; final bool sure; final String? date; }
Receipt readReceipt(List<ReceiptLine> lines, {required String today});
List<ReceiptLine> linesOf(String text);
int countShapes(Uint8List rgba, int width, int height, Rect box);
```

- [ ] Failing tests from the seven samples, typed payment texts, words for amounts up to lakhs and crores, real 7s, bad statuses, links, empty text and future dates. Implement. Commit `feat: read payment receipts`.

### Task 2: Sharing into the app

**Files:** Modify `lib/device.dart`, `lib/app.dart`, `lib/lock.dart`, `lib/ledger.dart`, `lib/store.dart`, `lib/screens/entry_form.dart`, `lib/screens/transaction.dart`, `firestore.rules`, `MainActivity.kt`, `AndroidManifest.xml`; create `lib/screens/import.dart`; test `test/screens/import_test.dart`.

**Produces:** `Tx.imported`, `Tx.reference`; `Device.takeShared()`, `Device.readPicture(path)`; `EntryForm(receipt:)`.

- [ ] Failing tests: the form is filled and says Imported from receipt; an unsure amount blocks saving until confirmed or typed; missing details are asked for; a known person is matched only when exactly one has that name; failed, pending and set-up receipts save nothing; a duplicate warns and can still be saved; a locked app waits and shows no details; an unreadable picture leaves an empty form; the picture is always deleted. Rules tests for the new fields.
- [ ] Implement. Commit `feat: share a receipt to the app`.

### Task 3: Whole app on Android

- [ ] Share pictures drawn for the test, not real ones, to the app on the virtual phone: open, closed and locked. Read the seven real receipts once more from the temporary folder and compare, then delete them. Run the acceptance test. Write `docs/stage-4-check.md`. Independent review, one fix pass, commit.
