# Rupolog

Your spending, and who owes whom, in one calm place. An expense and lending tracker for Android, iPhone and desktop, made in India for rupees and UPI.

**Try it: https://rupolog-eb04e.web.app** (sign in with Google; each person sees only their own records)

<p>
  <img src="docs/pictures/home.png" width="24%" alt="Home: monthly spending, what to receive and to pay, and recent transactions">
  <img src="docs/pictures/activity.png" width="24%" alt="Activity: every transaction by month, with search">
  <img src="docs/pictures/people.png" width="24%" alt="People: who owes you and whom you owe">
</p>

![The same app on a desktop, with a side bar and two columns](docs/pictures/desktop.png)

The names and amounts in the pictures are made up.

## What it does

- **Spending:** categories, a monthly budget, subscriptions that add themselves, and a comparison with the same days of last month.
- **Loans:** who owes you and whom you owe, repayments, and bills split with friends.
- **Reminders:** writes a polite message with your UPI ID and opens WhatsApp or SMS. You press Send yourself.
- **Receipts (Android):** share a PhonePe, Paytm or other UPI screenshot to the app and the form fills itself in. The picture is read on the phone and never uploaded.
- **Privacy:** fingerprint App Lock (Android), a button that hides every amount, and account deletion that removes everything.
- **Works offline (Android):** changes are sent when the internet is back.

It keeps records only. It never moves money.

## How it is made

Flutter, with Google sign-in and Cloud Firestore on Firebase's free plan. [The brief](Product-Brief-v2.md) says what was asked for, `docs/superpowers/plans/` holds the plans, and `docs/` holds what was checked at each stage and what was not. The first clickable mock-up is `demo/index.html`. Built with [Claude Code](https://claude.com/claude-code).

To run your own copy, make your own Firebase project ([steps](docs/set-up-firebase.md)) and put its settings in `lib/main.dart`.

## What you need

- Flutter 3.50 or newer, Android Studio with an Android virtual phone, and the Firebase command-line tools (`brew install --cask flutter`, `brew install firebase-cli`).
- Java, which Android Studio includes:

```bash
export JAVA_HOME="/Applications/Android Studio.app/Contents/jbr/Contents/Home"
```

## Run it on Android

1. Start the test database and sign-in service, and leave them running. Records are lost when they stop.

```bash
PATH="$JAVA_HOME/bin:$PATH" firebase emulators:start --only auth,firestore --project demo-expense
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
firebase emulators:start --only auth,firestore,hosting --project demo-expense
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

Anyone with a Google account, on the web and on Android, as the owner chose on 30 December 2026. Each person sees only their own records. The free plan's daily limits are shared by everyone.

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

## Licence

No licence has been chosen, so all rights are reserved. The fonts Inter and Dancing Script are under the SIL Open Font License, in `assets/fonts/OFL.txt`.
