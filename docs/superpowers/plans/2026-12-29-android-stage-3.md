# Android Stage 3 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Choose people from phone contacts, send reminders through WhatsApp or SMS with the user's UPI ID, and lock the app with the phone's own security.

**Architecture:** Message wording and lock timing are pure functions with tests. Everything that touches the phone (contact picker, opening another app, the fingerprint prompt, hiding the recent-apps preview) sits behind one small `Device` class, so screens can be tested without a phone.

**Tech Stack:** Adds `local_auth`, `url_launcher`, `shared_preferences` (all from the Flutter team) and `flutter_native_contact_picker` (read before adding: no permissions, no network, returns only the chosen contact).

**Spec:** `Product-Brief-v2.md` sections 02, 05, 06 and 08. Wording reference: `demo/index.html`.

## Global Constraints

Those of the stage 1 and 2 plans, and:

- No contacts permission. The app never reads the address book, only the one person picked.
- The app never sends a message and never claims one was sent.
- No custom PIN, and no biometric data. Only the phone's own prompt.
- The lock setting stays on this phone, not in the account. The UPI ID stays in the account.
- Locked means locked everywhere: launch, return, back button, panels, screen readers and the recent-apps preview.

## Review Focus

1. The phone's own fingerprint prompt, contact picker or date panel must not itself lock the app again and lose a form (Task 3).
2. Moving the phone's clock back must not keep the app unlocked (Task 3).
3. An edited reminder keeps its edits when the UPI switch changes; a UPI ID never reaches another account's message (Task 1).
4. Numbers typed as `098555 01001`, `+91 98555-01001`, `9855501001` or a foreign `+44…` open the right chat (Task 1).
5. Saving a budget must not erase the UPI ID, and the reverse (Task 1).

---

### Task 1: Reminders, UPI ID and Account

**Files:** Modify `lib/ledger.dart`, `lib/store.dart`, `lib/screens/home.dart`, `lib/screens/people.dart`, `firestore.rules`, `lib/icons.dart`; create `lib/device.dart`, `lib/screens/remind.dart`, `lib/screens/account.dart`; tests alongside.

**Produces:**
```dart
String reminder({required String name, required int paise, String? date, required String today, String upi = ''});
String toggleUpi(String message, String upi);
bool validUpi(String text);
String? internationalNumber(String text);     // '+919855501001', or null when it cannot be one
abstract class Device { Future<({String name, String phone})?> pickContact(); Future<bool> openChat(Channel channel, String number, String message); Future<AuthResult> authenticate(String reason); Future<void> hidePreview(bool hide); Future<LockSetting> readLock(); Future<void> writeLock(LockSetting s); }
enum Channel { whatsApp, sms }
// AppData gains: String get upi; void saveUpi(String upi); saveBudget and saveUpi each change only their own field.
```

- [ ] Failing tests: the brief's exact example for Rahul; the combined message names no date; the UPI sentence sits before Thanks and toggling keeps edits; two open loans for Kabir offer both and Everything; no Remind for someone who owes nothing; a missing number is asked for and saved to the contact; an unavailable WhatsApp says so and leaves SMS and Copy; the panel never says a message was sent; a bad UPI ID is refused; another account has none.
- [ ] Rules tests: the owner can save a UPI ID with or without a budget; other accounts cannot read it; an overlong one is refused.
- [ ] Implement, run, commit `feat: reminders, UPI ID and account`.

### Task 2: Phone contacts

**Files:** Modify `lib/screens/people.dart`, `lib/device.dart`; test `test/screens/people_test.dart`.

- [ ] Failing tests: choosing a contact fills the name and number for the user to check, then Add person saves it; cancelling changes nothing; a contact that cannot be read says to type the name; editing a contact can also fill from the phone.
- [ ] Implement, run, commit `feat: choose a phone contact`.

### Task 3: App Lock

**Files:** Create `lib/lock.dart`; modify `lib/app.dart`, `lib/main.dart`, `lib/screens/account.dart`, `MainActivity.kt`, `AndroidManifest.xml`; test `test/lock_test.dart`.

**Produces:**
```dart
class LockSetting { final bool on; final int minutes; }                 // 0, 1 or 5
bool shouldLock(LockSetting s, {required DateTime left, required DateTime now});
class LockGate extends StatefulWidget { … }                             // wraps the whole app
```

- [ ] Failing tests: off by default; turning on needs the prompt and cancelling leaves it off; launch is locked when on; cancelled and failed prompts keep it locked and show no amounts, also to screen readers; back does not reveal anything; returning within the delay does not lock and after it does; a clock moved back locks; turning off or choosing a longer delay needs the prompt, a shorter one does not; the prompt itself does not lock again; an open form survives; no phone security set up explains how to add it; if security was removed later, the app stays usable by explaining and offering the phone's settings rather than trapping the user.
- [ ] Implement, run, commit `feat: app lock`.

### Task 4: Whole app on Android

- [ ] Extend the acceptance run. On the virtual phone, with a temporary screen lock: turn App Lock on, reopen, cancel, unlock, and check the recent-apps preview. Pick a contact. Open the SMS app with the message filled in and do not send it. Write `docs/stage-3-check.md`, naming WhatsApp and fingerprint as unchecked. Independent review, one fix pass, commit.
