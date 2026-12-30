# Rupolog

A personal expense and lending tracker for Android, with iPhone to follow. It is being built in stages; see [the brief](Product-Brief-v2.md), the plans in `docs/superpowers/plans/` and the checks in `docs/`. The approved clickable demo is `demo/index.html`.

**Where it stands:** stage 5, with Google sign-in and a real Firebase project. Development builds use made-up accounts on this computer; add `--dart-define=TEST_DATABASE=false` to use the real project.

## What you need

- Flutter 3.50 or newer, Android Studio with an Android virtual phone, and the Firebase command-line tools (`brew install --cask flutter`, `brew install firebase-cli`).
- Java, which Android Studio includes:

```bash
export JAVA_HOME="/Applications/Android Studio.app/Contents/jbr/Contents/Home"
```

## Run it on Android

1. Start the test database and sign-in service, and leave them running. Records are lost when they stop.

```bash
PATH="$JAVA_HOME/bin:$PATH" firebase emulators:start --only auth,firestore --project demo-expense --import test/emulator
```

2. Start a virtual phone from Android Studio, then:

```bash
flutter run
```

A physical phone cannot reach the test database. To try the real accounts:

```bash
flutter run --dart-define=TEST_DATABASE=false
```

The APK for friends comes in stage 6.

## The web version, for iPhone and computers

The same app as a web page. App Lock, phone contacts, receipts from other apps and sharing the app file are left out there. To try it with the made-up accounts, build it and start the local server, then open http://localhost:5055:

```bash
flutter build web --no-web-resources-cdn --dart-define=TEST_DATABASE=true
```

```bash
firebase emulators:start --only auth,firestore,hosting --project demo-expense --import test/emulator
```

It is online at https://rupolog-eb04e.web.app since 30 December 2026, on the free plan. Ask the owner before publishing again. To publish, sign in with `firebase login`, build without the test database, and deploy:

```bash
flutter build web --no-web-resources-cdn
```

```bash
firebase deploy --only hosting --project rupolog-eb04e
```

The `ios` folder is not used.

## Who may use it

Only people on the guest list, on the web and on Android. In the Firebase console, open Firestore Database, then the `allowed` collection, and add a document named with the friend's Google address in small letters. The field in it is only a note. Removing the document shuts them out but keeps their records.

## Tests

```bash
flutter test
```

The full acceptance test needs the emulators and the virtual phone running:

```bash
flutter test integration_test/app_test.dart
```

The account privacy rules need Node 20 or newer. Run `npm --prefix test/rules install` once, then:

```bash
firebase emulators:exec --only firestore --project demo-expense "npm --prefix test/rules test"
```

## How it is put together

| Part | What it does |
|---|---|
| `lib/money.dart` | Reads and shows rupees, and does the calculator sums |
| `lib/ledger.dart` | Every lending and spending rule |
| `lib/session.dart`, `lib/root.dart` | Signing in and out |
| `lib/store.dart` | Saves and loads one account's records |
| `lib/look.dart` | The approved design |
| `lib/reminder.dart` | Reminder wording, UPI IDs and phone numbers |
| `lib/lock.dart` | App Lock |
| `lib/device.dart` | Everything asked of the phone: contacts, other apps, fingerprint |
| `lib/browser.dart`, `lib/page_web.dart`, `web/` | The same for a browser, and its page |
| `lib/screens/` | The screens |
| `firestore.rules` | Stops one account from reading another's records |

## Settings that will change

- The app ID is `com.ayus.rupolog`. It cannot change without everyone installing a new app.
- The Firebase values in `lib/main.dart` identify the project and are not secret. `firestore.rules` protects the records; publish it in the Firebase console after any change.
- Google sign-in accepts only apps signed with a key whose SHA-1 is in the Firebase project. The key for friends' builds must be added before sharing the APK.
