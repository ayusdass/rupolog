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
