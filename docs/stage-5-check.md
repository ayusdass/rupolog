# Stage 5 check: accounts

Checked 30 December 2026.

## What works

- Sign in with Google; each account sees only its own records. Signing in again brings them back.
- Adding, editing and deleting work offline and are sent once. Account says whether everything is saved.
- Signing out removes the phone's copy, and warns first if something has not reached the account.
- Without internet, the app says it shows only what is saved on the phone.
- Due subscriptions are added only after the server has confirmed the phone's records.
- App Lock also covers the next sign-in after signing out.

![Sign-in with test accounts, Account, and signing out](stage-5/account.png)

## Results

| Check | Result |
|---|---|
| Unit and screen tests | 221 pass |
| Database rule tests | 9 pass (rules unchanged since) |
| Rules in the real project | Identical to `firestore.rules`; a request without an account is refused (403) |
| Full app test on the virtual phone, local test accounts | Both pass: everyday use, and two accounts with restore and offline |
| Real app on the virtual phone | Opens; Google's account window appears, "to continue to Rupolog" |
| Real Google sign-in to the end | Not done yet: needs a person's own password |

The full app test had failed twice at one step. A "Saved" message from the previous page covered a row on the next form and blocked taps. Opening a page now clears it.

## Not checked

- Sign-in, restore and account separation with real Google accounts; two phones on one account.
- Physical phones, older Android versions, TalkBack and iPhone.
- If Google itself ends a session, the phone's copy is removed at the next start of the app, not at once.

## Version 1.1, after the owner's first test

Built 30 December 2026: Google or own profile picture, swiping between the four pages, wishlist links, shorter words (Gave loan, Paid back, Took loan, Got back, Personal), a contacts button that stands out, a budget slider, a + that asks which way the money goes, small glass effects, and the owner's logo.

![Sign-in page, Google's window and the icon among other apps](stage-5/version-1.1.png)

- 236 unit and screen tests pass, the database rule tests pass, and both full tests pass on the virtual phone.
- The updated rules are published, identical to `firestore.rules`. A stranger is still refused.
- Installs over version 1.0. The final file has parts for other processors removed; it was installed and opened, but the full tests ran on the build before that.
- Not seen yet: a real Google picture, and choosing a phone contact in this version.

## Version 1.2

Built 30 December 2026, 26 MB: sliding along the dock, the owner's line on Home, FAQs, contact, about, privacy policy, terms, delete account, and sharing the app file.

![Home, Account and sharing](stage-5/version-1.2-a.png)
![Delete account, About, Privacy policy and FAQs](stage-5/version-1.2-b.png)

- 249 unit and screen tests pass, and both full tests pass on the virtual phone. They now delete an account and find nothing of it left in the database.
- The release file installs over 1.1 and opens, and Google's account window appears. The first try right after the phone started gave an error; the second worked.
- Not checked: the Google check before deleting with a real account, sharing to WhatsApp, and reading a receipt in a release build.
- The privacy policy and terms were written for this app in plain words. No lawyer has checked them.
