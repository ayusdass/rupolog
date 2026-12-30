# Android Stage 5 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Each person signs in with their own Google account, and their records are saved to it and come back on a new phone.

**Architecture:** `lib/session.dart` hides Google and Firebase sign-in behind an `Accounts` interface, so tests use a fake and the virtual phone uses made-up accounts on the local emulators. `Root` shows the sign-in screen or one account's `ExpenseApp`, and never both. The real project's settings are added last, by the owner's own steps.

**Tech Stack:** Adds `google_sign_in`. Firebase Authentication and Firestore on the free Spark plan.

**Spec:** `Product-Brief-v2.md` stage 5 and sections 06 and 08.

## Global Constraints

Those of the earlier plans, and:

- No paid plan, no real project created or changed without the owner. No passwords or keys in the source.
- One account's records never appear under another, on screen or in the phone's copy.
- Signing out removes the phone's copy. If changes have not reached the account, the user is warned first.
- Due subscriptions are added only while the phone's records are confirmed by the server.
- Only the first sign-in needs a connection. Sync trouble is shown.
- The sign-in screen says plainly that whoever runs the Firebase project could see the records.

## Review Focus

1. Sign out with unsent changes, offline (Task 2).
2. Sign out and in as someone else, with a form or panel open (Task 2).
3. A new phone with a slow or missing connection must not look like an empty account (Task 1).
4. A phone with old records must not bring back a deleted subscription payment (Task 1).
5. Sign-in cancelled, offline, or refused (Task 2).

---

### Task 1: Knowing what the server has confirmed

**Files:** Modify `lib/store.dart`, `lib/app.dart`; test `test/store_test.dart`, `test/screens/trouble_test.dart`.

**Produces:** `AppData.confirmed` (every collection is up to date with the server). `addDueSubscriptions` does nothing until `confirmed`.

- [ ] Failing tests: no due entry from unconfirmed records, then one when confirmed; an empty unconfirmed account says it is waiting for the internet. Implement. Commit.

### Task 2: Signing in and out

**Files:** Create `lib/session.dart`, `lib/root.dart`, `lib/screens/sign_in.dart`; modify `lib/main.dart`, `lib/app.dart`, `lib/screens/account.dart`, `AndroidManifest.xml`; test `test/screens/sign_in_test.dart`.

**Produces:**
```dart
class Account { final String uid, name, email; }
enum SignInResult { ok, cancelled, offline, failed }
abstract interface class Accounts {
  Stream<Account?> get current;
  List<String> get testNames;                      // empty with the real service
  Future<SignInResult> signIn([String? testName]);
  Future<bool> allSent();                          // false if it cannot tell soon
  Future<void> signOut();                          // also removes the phone's copy
}
```

- [ ] Failing tests: sign in, cancelled, offline, failed; a returning user goes straight in; sign out asks, warns about unsent changes, and shows nothing of the old account; another account sees only its own records. Implement. Commit.

### Task 3: On Android with the local emulators

- [ ] Extend the acceptance test: two accounts kept apart; clear the app's storage, sign in again, and find the same records; an offline entry sent once after reconnecting; the phone's copy gone after signing out. Independent review, one fix pass, `docs/stage-5-check.md`.

### Task 4: The real project (needs the owner)

- [ ] The owner chooses the app's name, creates the free Firebase project and turns on Google sign-in, from written steps. Then: set the app ID and name, add the project's settings, publish the rules with the owner's go-ahead, and check sign-in, restore and account separation with a real account.
