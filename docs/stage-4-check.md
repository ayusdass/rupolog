# Stage 4 check: receipts

Checked 30 December 2026 on an Android 17 virtual phone and with automated tests.

## What works

- Share a payment screenshot or text to the app from another app's Share menu. The form opens filled in, marked "Imported from receipt". Nothing is saved until Save is pressed.
- Pictures are read on the phone by Google's text reader (ML Kit). They are not uploaded. The app's copy is deleted after reading, and the reader's usage statistics are switched off.
- Google's reader never recognised ₹ in the sample receipts. It left it out or read it as 7. The app looks for the sign itself, by its two bars. If it is not clearly there, the amount is red and must be confirmed.
- Failed, pending and set-up receipts are not added. A finished payment that mentions something pending or failed opens with a warning.
- The same receipt twice gives a warning, and can still be saved.
- A person is suggested only when exactly one active person has that name.
- With App Lock on, only "A shared payment is waiting" shows until unlocking. It is still waiting if Android stops the app.

![A receipt filled in, the duplicate warning, a known person, and the locked screen](stage-4/sharing.png)

## Results

| Check | Result |
|---|---|
| Unit and screen tests | 206 pass |
| Database rule tests | 9 pass |
| Full app test on the virtual phone | Passes. One earlier run failed at a stage 2 step while the computer was overloaded; the cause was not proven |
| Seven real receipts (PhonePe, Paytm, a third UPI app) | All right without a question: amount, name, date and direction. The one that only sets up an automatic payment is recognised as such |
| 900 drawn amounts in 10 fonts | None certain and wrong; ordinary ones certain in 273 of 300, unclear ones ask |
| Shares from the Files app: closed, open, twice, known person, failed, blank, locked, stopped while locked | As designed, with made-up receipts |
| Release build | Builds, 50 MB for 64-bit phones, before the last fixes |

## Not checked

- A real failed or pending receipt, Google Pay, BHIM, or a real bank message. Those rules use the usual wording.
- Sharing straight from PhonePe, Paytm or Google Pay, which may send a picture in another layout than a screenshot.
- Physical phones, older Android versions, TalkBack and iPhone. On iPhone, sharing comes in stage 7.
- PDFs and several pictures at once are not accepted.

The user's receipts are not in the project. Test samples keep their layout, with made-up names and numbers.
