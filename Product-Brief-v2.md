Build a working, free personal expense and lending tracker for Android and iPhone as a new project. The complete product brief follows below. First open both original design images in the design folder: 01-Home.png and 02-Add-and-Contact.png. Treat these as locked visual references. If they are missing, locate the extracted files or ask for them before attempting the UI. Preserve the originals.

Use Flutter for both platforms, so one codebase draws the same glass design on each, with a small Swift share extension on iPhone. Use Firebase on its free Spark plan: Authentication for Google sign-in and Cloud Firestore, with offline persistence, for records. The app name is undecided. Use the working title Expense Tracker, and settle the real name and app ID before creating the Google configuration. Avoid paid dependencies where practical. Start with a short implementation plan, then build in the stages below, stopping after each one so the owner can try it. Preserve unrelated work. Do not publish, send real reminders, or create paid services. Use documented placeholders for credentials, never secrets in source. If external configuration is missing, finish independent work and document exactly what remains.

Deliver runnable source code, automated tests for the ledger and edit flows, setup and run instructions for both platforms, required Google and native integration configuration, and an honest verification summary. Include screenshot comparisons where possible. Clearly identify anything untested. The approved screens and motion requirements are part of acceptance.

# Expense tracker: product and design brief, version 2

## 00 Audience and stages

This version is for the owner and a few friends. Build and finish Android first, delivered as an APK file they install directly, with no Play Store upload. iPhone follows as its own stage from the same Flutter code, so avoid Android-only choices where a shared one exists. Everything below that concerns iPhone applies to stage 7. Each person signs in with their own Google account and sees only their own records. Public store release comes later and is out of scope now. Leave these for that stage: store listings, privacy policy, in-app account deletion, and any extra sign-in option Apple requires. Features saved for later are listed in section 09; do not build them now.

The clickable demo in demo/index.html is the reference for behaviour and wording. Where it differs from the original images, the demo is what the owner approved.

Stage 1: Home with recent transactions, Activity, People, contact detail, Personal expenses and Wishlist; all five transaction types; add, edit and delete; the calculator; number warnings; and ledger tests. People are added by typing a name; choosing phone contacts comes in stage 3. Store records in Firestore from the start, against the local Firebase emulator, so stage 5 connects a real project instead of migrating data. Use test data only until stage 5.

Stage 2: categories with the chart, monthly budget, bill splitting, subscriptions and search.

Stage 3: contacts, reminders with the UPI ID, and app lock.

Stage 4: receipt import.

Stage 5: real Google sign-in, sync and restore. Before one account can be used on two phones, due subscriptions must wait until the server has confirmed the phone's records. Otherwise a phone with old data could bring back an entry deleted on the other one.

Stage 6: motion polish, accessibility and real-phone checks, then a signed release APK for friends. Sign every release with the same key, kept outside the source code and backed up by the owner, because losing it means friends cannot update without reinstalling. Use Google's free limited distribution account (up to 50 authorized devices, no government ID), because Google is extending developer verification worldwide during 2027.

Stage 7, changed by the owner on 30 December 2026: a web version for iPhone and desktop instead of a separate iPhone app. One address, the same Google accounts and records, on Firebase's free hosting. It can be added to an iPhone's Home Screen and uses the wider screen on a desktop. App Lock, phone contacts and receipt sharing do not work in a browser, so they are hidden there. Decide with the owner who may sign in, and ask before putting anything online.

Set aside, unless the owner asks for it again: a native iPhone app, including the share extension, Face ID or Touch ID, and the iPhone acceptance checks. An iPhone app file (IPA) cannot be passed around like an APK, so sharing with friends needs the paid Apple Developer Program. Do not buy it; leave that decision to the owner.

## 01 Keep the approved design

The two original PNGs define the visual design for all three screens. Preserve the layout, spacing, proportions, typography hierarchy, rounded corners, thin highlights, glass refraction, translucent teal wave, icons, control placement and solid, readable contact rows. Match by eye at phone scale. Reference colors are mist white #F4F7FA, deep navy #10233D and teal #00766C, with their tints and opacity variations. Use red #B3261E only for input warnings and error messages, as the owner asked; never for balances or amounts. Going over the monthly budget is such a warning. Otherwise do not introduce a fourth accent, red/green coding, charts beyond the category bars on Personal expenses, extra dashboard cards, new branding or a redesigned navigation bar.

Build native-feeling, accessible, interactive controls. The physical phone, camera cutout, studio background and simulated status bar belong to the photo. Let the OS render its own system UI. Never use a full mockup as the app screen. Adapt to safe areas, keyboard, long names, larger text and small phones. The two reference files are immutable. When adding missing screens or states, reuse the exact same design language.

Use the light appearance only, even when the phone is set to dark. Dark mode is on the later list in section 09. The two images use slightly different lettering, so use one bundled font, Inter, on both platforms. Redraw the teal wave as a vector or shader that matches the images as closely as possible, unless the original artwork is supplied.

The later request for plus and minus signs is the only intentional change to the visible balance formatting. History amounts stay unsigned, as shown. Add signs to outstanding amounts while preserving their existing placement and labels. The examples in the images are illustrative data only.

## 02 Home and people

Keep Overview, the account avatar, the monthly spending card and period selector, To receive and To pay, Personal expenses, Recent transactions, and the floating Home / Activity / People / Wishlist dock with its separate teal + button. The period selector filters spending. Keep outstanding balances current across all dates. The selector offers any calendar month, defaults to the current one, and changes the card label to match, e.g. Spent in Nov. Recent transactions replaces the People list on the original Home image, as the owner asked, in the same solid white rows. It shows the five newest transactions of any type by date, whichever month the selector shows, and See all opens Activity. The add-person control moves to the People tab.

Personal expenses opens the purchase history for the selected period and supports adding a purchase with amount, date and purpose. The + button starts a manual transaction. Activity shows the full timeline. The People tab shows every saved contact and net balance, including settled ones. Tapping a person opens the approved contact detail with balance, Record payment, Remind, dated History, Add transaction and the contact edit control.

Let users choose individual phone contacts or enter a name and optional number manually. Handle denied permissions and missing numbers. Never upload the entire address book. Use a stable contact ID, not the display name, so two people with the same name stay separate.

A person can be archived only when Settled. Archiving hides them from lists and pickers but keeps their transactions in Activity. Archived people can be viewed and restored from the People tab.

Personal expenses also shows, for the selected month, spending by category: one row each, largest first, with the amount, its share of the month and a single-colour teal bar. Categories are Food, Groceries, Travel, Shopping, Bills, Health, Fun, Gifts and Other. A personal expense has one category, Other unless changed.

Monthly budget is one optional amount. While the current month is selected, the spending card shows a thin bar and what is left. From 80% it says Close to budget with a warning icon; above 100% it says how far over, in red. Saving an expense that crosses 80% or 100% also shows a message. Lending and borrowing never count.

Subscriptions are monthly payments with a name, amount, next date and category. When the app opens, every due date that has passed is added once as an ordinary personal expense on that date. Build its ID from the subscription and date, so two phones cannot add it twice. A payment on the 31st falls on the last day of shorter months, then returns to the 31st. Changing or removing a subscription never changes past entries. The app records these; it does not pay them.

Activity has a search box that filters as the user types, by name, merchant, note, type, category, amount and date. Every word typed must match.

Wishlist is for things to buy later. It is a fourth tab in the floating dock, after People, in the same style: Home / Activity / People / Wishlist, with the separate + button unchanged. This is the only owner-approved change to the dock in the original image. The + button still adds a transaction; the Wishlist screen has its own Add item button. Each item has a name and a price, and can be added, edited or removed. The screen shows the planned total. Wishlist items never count toward spending or balances. I bought it opens Add expense filled in with the price and the item name as the note. The item leaves the wishlist only when that expense is saved, and both changes are saved together. Cancelling keeps the item.

## 03 Five transaction types

Store positive INR amounts as integer paise with a local calendar date, stable ID, owner, type, optional note and linked person where applicable. For a personal purchase allow a merchant or description without creating a debt contact. Default to today and make date and amount editable. The amount field opens the number keypad and accepts only digits and one decimal point, with at most two decimals. Letters and symbols never appear, whether typed or pasted. Phone number fields refuse letters too. When something is refused, show a warning directly under the field, such as Only numbers are allowed, and clear it on the next valid entry. This applies to wishlist prices too. Require a person for all four lending and borrowing types.

The + button opens Add expense for money going out, with Personal expense selected. The screen title is a dropdown, styled like Spent this month, that switches between Add expense (money out) and Add money received (money in). The top card is where amount, date and merchant or person are edited: tapping each value edits it in place. Choosing a lending or borrowing type adds a Person row directly below Payment type, in the same row style. The main button reads Save expense for a personal expense and Save for everything else.

A calculator button sits beside the amount in the top card, for adding up several items. It opens a panel with number keys, +, −, ×, ÷, equals, clear and delete, showing the sum and a running total. × and ÷ are worked out before + and −, and the answer is rounded to the nearest paisa. Use total puts the answer in the amount; Cancel leaves the amount as it was. It starts from any amount already entered. Refuse a total of zero or less, dividing by zero and amounts that are too large. Only the final amount is saved, not the sum.

A new personal expense can be split with friends. The user picks who shared it and who paid; the bill is divided equally, and whoever paid takes any odd paise. If the user paid, save their own share as a Personal expense and each friend's share as Money lent. If a friend paid, save the user's share as a Personal expense and the same amount as Money borrowed from that friend. Save all of the entries or none. Only the user's share counts as spending. Each entry shows the split and the whole bill, and is then edited on its own. Unequal shares are out of scope.

Use the approved Add expense layout for outgoing payments. Personal expense increases spending only. Money lent increases that person's signed balance. Loan repayment means I repaid someone I borrowed from and increases their negative balance toward zero.

For incoming money, reuse that layout with Money borrowed and Repayment received. Money borrowed decreases the signed balance. Repayment received means someone paid me back and reduces their positive balance toward zero. Record payment should suggest the appropriate repayment direction. Support partial payments. A repayment must not take a balance through zero. If it would, let the user correct the amount or split it: the repayment settles the balance and the excess is saved as a second entry, Money borrowed when they overpaid the user, or Money lent when the user overpaid them. Example: Rahul owes ₹600 and pays ₹700, giving Repayment received ₹600 and Money borrowed ₹100. Save both entries together or neither. If editing or deleting an entry would switch who owes whom, show the balance before and after and ask before saving.

For each person, balance = money lent − repayments received − money borrowed + loan repayments. Positive means Owes you, e.g. +₹600. Negative means You owe, e.g. −₹250. Zero means Settled, ₹0. To receive sums positive balances. To pay sums negative balances and shows the minus sign. Do not offset different people against one another. Only Personal expense counts toward monthly spending. Use Indian digit grouping and preserve paise.

## 04 Receipt sharing and edits

Register the app as a share destination on Android and iPhone. On Android, sharing opens the prefilled form. On iPhone, a share screen has no supported way to open the main app, so it stores the import privately on the device and says “Saved. Open the app to finish.” The form is waiting at next launch. Accept plain payment text, receipt images and screenshots from a payment app or gallery. Use on-device text recognition for images. Prefill the amount, recipient or payer, and date where available. Show Imported from receipt. Allow the user to correct every extracted value, choose the payment type and add a purpose or note before saving once. Text recognition can misread ₹ as a digit, turning ₹600 into 7600. When the symbol was not clearly recognized, or the reading is doubtful, highlight the amount and ask the user to confirm it before saving.

Match contacts cautiously. If information is missing, ambiguous, a link alone, or unreadable, keep the form editable and ask only for missing details. Do not treat pending or failed payments as successful. Warn about possible duplicates without silently discarding legitimate repeated amounts. Import is user-initiated. No bank access, payment execution, Google Pay dependency or background inbox scanning.

Every transaction, including imported ones, opens from its history row with an Edit action. Support date, amount, type, person or merchant and note corrections. Update the original entry atomically. Recalculate both affected months, balances, histories and reminder previews. Never append a second transaction on edit. Cancel leaves the original intact. The edit screen also has Delete, with a confirmation naming the amount, date and person or merchant. Deleting recalculates the same totals as an edit. Changing a record never changes the actual payment.

## 05 WhatsApp and SMS reminders

For an outstanding receivable, Remind opens a short, editable message preview using the selected person's name, original lending date and outstanding amount after repayments. Example: “Hi Rahul, ₹600 is still due from the amount I lent you on 5 Dec. Could you please send it back when you can? Thanks!”

When several loans are open, let the user choose a specific outstanding loan with its correct date and remaining balance, or use a combined reminder without inventing a single date. Work out what is left on each loan from the records, rather than storing it: repayments received plus money borrowed, less loan repayments, clear that person's Money lent entries oldest first. A reminder never asks for more than the person's current net balance. Example: lend ₹1,000, then borrow ₹400 from the same person, and the reminder asks for ₹600. Do not request money for a settled balance or money the user owes.

The user can save their own UPI ID in Account. Reminders then include “You can pay me on UPI at name@bank.” before Thanks, with a switch to leave it out. Turning the switch on or off keeps other edits to the message. If no ID is saved, Remind offers to add one. A UPI ID must look like name@bank. It is text for the friend to copy, not a payment button, and the app never moves money.

Offer WhatsApp and SMS. Open the appropriate composer addressed to the contact using the user's own configured account or SIM. Let the user review and press Send. If the number is missing, ask for it. Treat a 10-digit number without a country code as Indian (+91). Show the year in a date when it is not the current year. If a channel is unavailable, offer the other channel or Copy message. Opening a composer does not prove delivery.

## 06 Account and native app lock

This is a free personal app for Android and iPhone. Use English throughout. Support Google sign-in, account creation on first successful sign-in, returning user sessions and sign-out through the profile. Persist records across restarts and isolate data by account, enforced by Firestore security rules as well as the app. Records sync to the user's account, so signing in on a new phone restores them. Adding, editing and deleting work offline and sync later; only the first sign-in needs a connection. Sync failures are shown, never silent. On sign-out, clear visible user state and the on-device copy, and prevent cross-account access. If some changes have not synced, warn before signing out so they are not lost. Tell friends plainly that whoever owns the Firebase project can technically see stored records in its console. Request only necessary permissions. Keep private data out of logs. No paid feature gates.

Provide App Lock in privacy settings. Use Android's system biometric prompt with supported device credentials as fallback, and iPhone Face ID or Touch ID with the existing device passcode. Never implement a custom PIN or capture biometric data. Allow enabling, disabling and selecting when the app re-locks after backgrounding. Require authentication to weaken an enabled lock. If device security is unavailable, explain how to set it up.

When locked, hide financial data in app previews and gate launch, resume and shared receipt entry before displaying sensitive details. Cancelled authentication keeps the app locked. Protect pending imports and avoid retaining receipt images unnecessarily. Google login and local unlock serve separate purposes.

## 07 Subtle Liquid Glass motion

Give every enabled button and tappable control light press and release feedback, including +, Back, Save, Edit, Remind, profile, list rows and dock tabs. Use a tiny scale or highlight change with a quick, soft return. Keep touch targets stable. Avoid repeated saves during animation.

On tab switches, glide a glass highlight to the selected item. On screen changes, gently blend the glass tint, highlights and depth with a short content transition. Preserve platform back gestures. Keep text sharp and stationary at rest. No heavy bounce, flashing, continuous shimmer or changes to the approved static design.

Suggested starting values, adjustable after testing: 0.98 press scale, 90–130 ms press feedback and 200–280 ms transitions. Respect Reduce Motion or disabled system animations with minimal fades or immediate changes. Verify smooth interaction on real devices.

## 08 Acceptance checks

Use test fixtures only. Lend Rahul ₹1,000 on 5 Dec and receive ₹400 on 10 Dec. His balance is +₹600 and the reminder references 5 Dec and ₹600. Borrow ₹250 from Priya and lend Kabir ₹900. The summary shows +₹1,500 to receive and −₹250 to pay. None of these affect monthly spending.

Edit Rahul's original loan to ₹1,200 on 6 Dec. He now owes +₹800. The reminder updates the amount and date. Total to receive becomes +₹1,700. Repay Priya ₹250 and confirm Settled. Verify two different contacts with the same name remain independent.

Import a ₹600 Fresh Mart receipt, choose Personal expense, add Groceries and save once. Spending rises by ₹600 only. Move it to another month, change it to ₹650 and confirm both months recalculate. Test duplicate shares, unclear receipts, manual entries, cancellation and failed payment text.

Check all navigation and controls, account switching, persistence, locked receipt import, device authentication cancellation, reminder previews without sending, and reduced motion. Compare side-by-side screenshots of the three implemented screens with the original PNGs. Document any differences and distinguish verified results from checks requiring device access or credentials.

Delete the Fresh Mart purchase and confirm that month's spending falls and no balance changes. Delete a repayment and confirm the balance, total and reminder update. Record ₹700 from someone who owes ₹600, split it, and confirm the balance is −₹100 with two entries. Lend ₹1,000 to and borrow ₹400 from one person, and confirm the reminder asks for ₹600.

Confirm a person with a balance cannot be archived. Add an entry offline, reconnect and confirm it syncs once. Sign in on a second device and confirm everything is restored. Confirm security rules refuse one account reading another's records. Test real receipt samples with private details removed, including a misread ₹, a failed payment and a pending payment.

Add Jeans at ₹1,999 to the wishlist and confirm spending does not change. Tap I bought it and cancel: the item stays. Tap it again, change the price to ₹1,800 and save: spending rises by ₹1,800 only and the item leaves the list.

Home shows the five newest transactions, newest first. Adding, editing or deleting one updates that list, and See all opens the full history.

In the calculator, 120 + 45.50 + 80 gives ₹245.50, 3 × 40 + 10 ÷ 4 gives ₹122.50 and 100 ÷ 3 gives ₹33.33. Dividing by zero cannot be used, and Cancel keeps the earlier amount.

Split ₹1,000 with Rahul and Priya after paying: spending rises by ₹333.34 and each owes ₹333.33 more. Split ₹900 with Rahul and Kabir after Kabir paid: spending rises by ₹300, the user owes Kabir ₹300 and Rahul's balance does not change.

With a ₹15,000 budget and ₹12,450 spent, the card says ₹2,550 is left and warns. Another ₹2,600 shows ₹50 over. A subscription due on 31 Dec is added on 31 Dec, 31 Jan, the last day of February and 31 Mar, once each, even after reopening. Searching rahul repayment finds only his repayment. A reminder includes the saved UPI ID, and another account never sees it.

## 09 Bucket list: features for later

The owner wants these, but not in the first version. Do not build them until asked.

- **Dark mode.** Two versions were tried in the demo and the owner did not like the colors. Start with a new color design and get it approved before building.
- **Payment proof.** Attach a photo or screenshot to a lending, borrowing or repayment entry. It worked in the demo and was removed to keep the database free and simple. Firebase's file storage needs a paid plan, so decide first where pictures are kept: shrunk inside Firestore, or only on the phone.
