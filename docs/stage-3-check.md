# Stage 3 check

Checked on 29 December 2026 on the Android virtual phone "Medium Phone" (Android 17), with the local test database. Nothing was checked on a physical phone.

| Account | Locked | Recent apps, unlocked | Phone contact | Reminder | SMS, not sent |
|---|---|---|---|---|---|
| ![](stage-3/account.png) | ![](stage-3/locked.png) | ![](stage-3/recent-apps.png) | ![](stage-3/contact.png) | ![](stage-3/remind.png) | ![](stage-3/sms.png) |

## Verified on the virtual phone

- **App Lock** with a temporary phone PIN: Android's own prompt appears; the right PIN turns the lock on, opens the app and turns the lock off; cancelling keeps it locked. The app is locked after leaving it, after a forced close and after restarting the phone.
- **Recent apps** shows only a lock while the app is open, and a blank page after leaving it.
- **Phone contacts:** Android's own list opens, no permission is asked for, the chosen name and number fill the form, and App Lock does not interrupt.
- **SMS** opens a chat with +91 98555 01001 and the whole message filled in. Nothing was sent.
- **WhatsApp missing:** the app says so and offers SMS and Copy.
- The acceptance run from stages 1 and 2 still passes.

158 unit and screen tests and 8 privacy rule tests pass.

## Problems found and fixed on the way

- On some older phones, the right PIN could lock the app again straight away. Found in review and reproduced in tests.
- Records could be drawn for a moment before the lock when coming back. Found in review.
- Recent apps showed live balances just after leaving. Found on the virtual phone.
- Changing the phone's clock could keep the app open. It now uses a timer nobody can set.
- Leaving while the PIN prompt was open was not counted as leaving.
- A UPI ID added from a reminder did not always reach that message.
- Too short or too long Indian numbers, and numbers such as +44 (0)20, were mishandled.

## Known limit

The first time Google's Contacts app is ever opened on a phone, it loses the first pick. The app says no contact came back and asks to try once more; the second try works.

## Not verified

- **WhatsApp itself.** It is not on the virtual phone. The link follows WhatsApp's format and is covered by tests only.
- **Fingerprint and face.** Only a PIN was used. All three go through the same Android prompt.
- **Older Android.** The PIN fix is tested in every order of events, but not on a real Android 7 to 10 phone.
- Any physical phone, split screen, and TalkBack by ear.
- iPhone, real sign-in, more than one phone, and the release APK, which belong to later stages.
