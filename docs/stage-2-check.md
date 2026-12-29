# Stage 2 check

Checked on 29 December 2026 on the Android virtual phone "Medium Phone" (Android 17), with the local test database. Nothing was checked on a physical phone.

| Personal expenses | Add expense | Split | Subscriptions | Search |
|---|---|---|---|---|
| ![](stage-2/expenses.png) | ![](stage-2/add-expense.png) | ![](stage-2/split.png) | ![](stage-2/subscriptions.png) | ![](stage-2/search.png) |

## Verified

- 118 unit and screen tests and 7 privacy rule tests pass.
- The acceptance run passes on the virtual phone with the real Firebase libraries and the real privacy rules. Besides the stage 1 steps, it sets a ₹1,000 budget, splits ₹1,000.01 with Kabir, records two overdue subscription payments once each, goes over budget by ₹245.51, searches, and finds everything unchanged after reopening.
- The new parts of Add expense were readable at 200% text size. Automated tests check the other new screens for overflow at that size.

## Problems found and fixed on the way

- **The app could not open with the real privacy rules.** They refused to list the budget record. The Android run and the independent review both found this. A rules test now lists everything the app loads.
- **The keyboard came back over the form after every panel.** The Android run found this.
- Friends with the same name looked alike in the split panel; some date searches found nothing; one message could be untrue; long messages left the screen too soon; and + worked before the records had loaded.

## Must be done in stage 5

Once one account works on two phones, a phone with old data could bring back an entry deleted on the other through its subscriptions. The brief says how to prevent it. It cannot happen now.

## Not verified

- Any physical phone, TalkBack by ear, Android versions other than 17, and iPhone.
- Real sign-in, more than one phone, and the release APK, which belong to later stages.
