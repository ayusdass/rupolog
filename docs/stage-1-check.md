# Stage 1 check

Checked on 29 December 2026 on the Android virtual phone "Medium Phone" (Android 17, 1080 × 2400), with the local test database. Nothing was checked on a physical phone.

## Compared with the approved images

Original on the left, the app on the right.

**Home**

![Home, original beside the app](stage-1/home.png)

**Add expense**

![Add expense, original beside the app](stage-1/add-expense.png)

**Contact**

![Contact page, original beside the app](stage-1/contact.png)

Differences from the images:

| Difference | Why |
|---|---|
| + and − on outstanding balances | Asked for in the brief |
| Home shows Recent transactions where People was | Owner's choice in the demo |
| No account circle at the top right of Home | It opens Account, which arrives with app lock and sign-in in later stages |
| Wishlist is a fourth tab in the dock | Owner's choice in the demo |
| No Remind button on the contact page | Reminders are stage 3 |
| Calculator button, and small arrows on the title and date in Add expense | Owner's choice in the demo |
| "Imported from receipt" is not shown | Receipts are stage 4 |
| The wave is redrawn and slightly simpler | No original artwork file |
| One font, Inter, on every screen | The two images use slightly different lettering |
| Row text is slightly smaller than in the Add expense and contact image | Sizes follow the approved demo |

## Verified

- 73 unit and screen tests, and 5 privacy rule tests, pass. One account cannot read or change another's records.
- The acceptance test passes on the virtual phone with the real Firebase libraries: lend ₹1,000 and receive ₹400, borrow ₹250, lend ₹900, see +₹1,500 and −₹250, change the loan to ₹1,200, repay Priya until Settled, add a purchase with the calculator, then reopen with every record unchanged.
- **Offline:** a ₹600 purchase saved in airplane mode appeared at once, and reached the database exactly once after reconnecting.
- **Reopening:** records were still there after the app was force-closed.
- **Large text:** Home, People, contact and Add expense were readable at 200% text size, with animations turned off.
- **Blocked database:** with access refused, the app kept showing saved records under a clear message, and one tap reconnected it.
- The number keypad opens for amounts.
- An independent code review found nothing critical. Its three important findings, and one it rated minor, were fixed with a failing test first.

## Not verified

- Any physical phone, including how smooth the motion feels there.
- TalkBack, by ear. Labels are covered by tests only.
- Android versions other than 17.
- iPhone. The `ios` folder has not been built.
- Real sign-in, more than one device, and the release APK. These belong to later stages.

## Known small issues, not fixed yet

- Deleting a loan that was fully repaid changes Settled to You owe without asking first. If the person is archived, they then have a balance.
- "I bought it" uses the saved wishlist price, not a price just typed in the same panel.
- In the calculator, pressing = on a total below zero makes the next digit start a new sum.
- The person picker and Wishlist are not sorted.
- Renaming an archived person closes their page.
- "Enter an amount above ₹0." stays until the next Save, even after an amount is typed.
- The "Saved" message briefly covers part of Wishlist's Add item button.
