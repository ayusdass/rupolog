# Rupolog

Your spending, and who owes whom, in one calm place. An expense and lending tracker for Android, iPhone and desktop, made in India for rupees and UPI.

**Try it: https://rupolog.web.app** (look around freely; sign in with Google to save. Each person sees only their own records)

<p>
  <img src="docs/pictures/home.png" width="24%" alt="Home: monthly spending, what to receive and to pay, and recent transactions">
  <img src="docs/pictures/activity.png" width="24%" alt="Activity: every transaction by month, with search">
  <img src="docs/pictures/people.png" width="24%" alt="People: who owes you and whom you owe">
</p>

![The same app on a desktop, with a side bar and two columns](docs/pictures/desktop.png)

<p>
  <img src="docs/pictures/dark.png" width="22%" alt="Home in dark mode, black and emerald">
  <img src="docs/pictures/widgets.png" width="42%" alt="Two of the Home Screen widgets, light and dark">
  <img src="docs/pictures/icon-menu.png" width="30%" alt="Holding the app icon offers Add expense, Money received and I lent money">
</p>

<img src="docs/pictures/report.png" width="48%" alt="A monthly report as a PDF, with the total, the budget, categories and every expense">

The names and amounts in the pictures are made up.

**Android app:** download it from the [releases page](https://github.com/ayusdass/rupolog/releases). What changed in each version is in [CHANGELOG.md](CHANGELOG.md).

## What it does

- **Spending:** categories, a monthly budget, subscriptions that add themselves, and a comparison with the same days of last month.
- **Loans:** who owes you and whom you owe, repayments, and bills split with friends.
- **Monthly report:** one month as a PDF or a spreadsheet.
- **Reminders:** writes a polite message with your UPI ID and opens WhatsApp or SMS. You press Send yourself. On Android, a notification can also tell you before a subscription renews.
- **Quick to add (Android):** three Home Screen widgets, and shortcuts when you hold the app icon.
- **Light or dark:** or the same as your device.
- **Receipts (Android):** share a PhonePe, Paytm or other UPI screenshot to the app and the form fills itself in. The picture is read on the phone and never uploaded.
- **Privacy:** fingerprint App Lock (Android), a passcode (website), a button that hides every amount, and account deletion that removes everything.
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

The finished app file is on the [releases page](https://github.com/ayusdass/rupolog/releases).

## The web version, for iPhone and computers

The same app as a web page. App Lock, phone contacts, receipts from other apps, widgets, renewal notifications and sharing the app file are left out there. To try it with the made-up accounts, build it and start the local server, then open http://localhost:5055:

```bash
flutter build web --no-web-resources-cdn --dart-define=TEST_DATABASE=true
```

```bash
firebase emulators:start --only auth,firestore,hosting --project demo-expense
```

It is online at https://rupolog.web.app, on the free plan. The first address, rupolog-eb04e.web.app, leads there. Ask the owner before publishing again. To publish, sign in with `firebase login`, build without the test database, and deploy:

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
| `lib/receipt.dart` | Finds the amount, name, date and direction in a payment receipt |
| `lib/session.dart`, `lib/root.dart` | Signing in and out |
| `lib/store.dart` | Saves and loads one account's records |
| `lib/copy.dart`, `lib/report.dart` | Writes the records as a spreadsheet file, and one month as a PDF |
| `lib/home_widgets.dart`, `lib/renewals.dart` | What the Home Screen widgets show, and when to tell about subscriptions |
| `lib/look.dart`, `lib/icons.dart` | The design: glass cards, bottom bar, side bar, colours and icons |
| `lib/reminder.dart` | Reminder wording, UPI IDs and phone numbers |
| `lib/lock.dart`, `lib/passcode.dart` | App Lock, and the website's passcode |
| `lib/device.dart` | Everything asked of the phone: contacts, other apps, fingerprint |
| `lib/browser.dart`, `lib/page_web.dart`, `web/` | The same for a browser, and its page |
| `lib/about.dart` | The words of the FAQs, privacy policy and terms |
| `lib/screens/` | The screens |
| `android/` | The Android app's own part: receipts from other apps, widgets, icon shortcuts, notifications, and hiding records in recent apps |
| `firestore.rules` | Stops one account from reading another's records |
| `test/`, `integration_test/` | The automatic checks |

## Packages it uses

| Package | What Rupolog uses it for |
|---|---|
| [firebase_core](https://pub.dev/packages/firebase_core) | Connects the app to its Firebase project |
| [firebase_auth](https://pub.dev/packages/firebase_auth) | Keeps each person signed in |
| [cloud_firestore](https://pub.dev/packages/cloud_firestore) | Stores the records, and keeps a copy for when there is no internet |
| [google_sign_in](https://pub.dev/packages/google_sign_in) | Google's account window on Android |
| [google_mlkit_text_recognition](https://pub.dev/packages/google_mlkit_text_recognition) | Reads the text in a receipt picture, on the phone itself |
| [local_auth](https://pub.dev/packages/local_auth) | Fingerprint, face or screen lock for App Lock |
| [flutter_native_contact_picker](https://pub.dev/packages/flutter_native_contact_picker) | Picks one phone contact without access to the rest |
| [image_picker](https://pub.dev/packages/image_picker) | Chooses a profile picture |
| [web](https://pub.dev/packages/web) | Saves the downloaded records and reports from a browser |
| [url_launcher](https://pub.dev/packages/url_launcher) | Opens WhatsApp, SMS, email and shop links |
| [shared_preferences](https://pub.dev/packages/shared_preferences) | Remembers App Lock, hidden amounts and other choices on the device |
| [material_ui](https://pub.dev/packages/material_ui) | The basic buttons, fields and panels that the design is built on |
| [cupertino_icons](https://pub.dev/packages/cupertino_icons) | Icon font that Flutter's own iPhone-style parts expect |
| [flutter_svg](https://pub.dev/packages/flutter_svg) | Draws the icons sharply at any size |
| [intl](https://pub.dev/packages/intl) | Writes amounts the Indian way, such as ₹1,00,000 |
| [ffi](https://pub.dev/packages/ffi) | Asks the phone how long it has been on, so App Lock cannot be fooled by changing the clock |

Only for testing: [fake_cloud_firestore](https://pub.dev/packages/fake_cloud_firestore), a pretend database; [flutter_lints](https://pub.dev/packages/flutter_lints), which points out risky code; and Flutter's own `flutter_test` and `integration_test`.

## Settings that will change

- The app ID is `com.ayus.rupolog`. It cannot change without everyone installing a new app.
- The Firebase values in `lib/main.dart` identify the project and are not secret. `firestore.rules` protects the records; publish it in the Firebase console after any change.
- The finished Android app is signed with the owner's permanent key, which is kept outside this project. See [the notes](docs/set-up-firebase.md).

## Licence

No licence has been chosen, so all rights are reserved. The fonts Inter and Dancing Script are under the SIL Open Font License, in `assets/fonts/OFL.txt`.
