/// The words of the help and about pages. Keep them true: change them together
/// with what the app stores or does.
library;

/// The same as in pubspec.yaml; a test compares them.
const appVersion = '1.7.0';
const website = 'rupolog.web.app';
const contactEmail = 'itsayusdas@gmail.com';
const ownerGitHub = 'https://github.com/ayusdass', ownerInstagram = 'https://www.instagram.com/ayusdass';
const sourceCode = '$ownerGitHub/rupolog', androidApp = '$sourceCode/releases/latest';
const newestRelease = 'https://api.github.com/repos/ayusdass/rupolog/releases/latest';
const _changed = 'Last changed on 1 January 2027.';

/// The version in GitHub's answer about the newest release, such as 1.6.0.
/// Null when it is not what this app's releases look like.
String? releaseVersion(Object? answer) => answer is Map ? RegExp(r'^v(\d+\.\d+\.\d+)$').firstMatch('${answer['tag_name']}')?.group(1) : null;

/// The app file of a version, as every release names it.
String appFile(String version) => '$sourceCode/releases/download/v$version/Rupolog-$version.apk';

bool isNewer(String version, {String than = appVersion}) {
  final a = version.split('.').map(int.parse).toList(), b = than.split('.').map(int.parse).toList();
  for (var i = 0; i < 3; i++) {
    if (a[i] != b[i]) return a[i] > b[i];
  }
  return false;
}

typedef Passage = ({String title, String text});

const faqs = <Passage>[
  (title: 'How do I add something?', text: 'Tap +, then choose Expense or Money received. Enter the amount, choose what it was, and tap Save.'),
  (
    title: 'What do Gave loan, Paid back, Took loan and Got back mean?',
    text:
        'Gave loan: you gave someone money, and they owe you.\n'
        'Got back: they returned money they owed you.\n'
        'Took loan: someone gave you money, and you owe them.\n'
        'Paid back: you returned money you owed.\n'
        'Personal is your own spending. Loans are never counted in it.',
  ),
  (title: 'Does Rupolog move any money?', text: 'No. It only keeps a record of what you enter. Pay in your usual payment app or in cash.'),
  (
    title: 'How do I add a payment from PhonePe, Paytm or Google Pay?',
    text: 'Open the receipt or a screenshot of it, tap Share, and choose Rupolog. The form opens filled in. Check it, then tap Save.',
  ),
  (title: 'Why is the amount red?', text: 'The ₹ sign on the receipt was not clear, so a digit may be wrong. Choose the right amount before saving.'),
  (title: 'How do I split a bill?', text: 'Tap +, then Expense, and enter the whole bill. Tap Split with friends, and choose who shared it and who paid.'),
  (
    title: 'How do I remind someone?',
    text: 'Open the person in People and tap Remind. Rupolog writes a message and opens WhatsApp or SMS. Nothing is sent until you press Send there.',
  ),
  (
    title: 'Does it work without internet?',
    text: 'Yes. Only signing in needs it. What you add is saved on the phone and goes to your account when the internet is back. The web version needs internet to open.',
  ),
  (
    title: 'I have a new phone. Are my records gone?',
    text: 'No. Install or open Rupolog there and sign in with the same Google account. Your records come back.',
  ),
  (
    title: 'How do I add a widget?',
    text:
        'Hold an empty place on your Home Screen, tap Widgets and find Rupolog. There are three: Quick add, This month, and To receive and to pay. '
        'They show what the app last knew. Anyone who sees your Home Screen can read them. To show dots instead, turn on Hide amounts on widgets in Account.',
  ),
  (
    title: 'Is there a faster way to add something?',
    text:
        'Yes. Hold the Rupolog icon on your phone and choose Add expense, Money received or I lent money. With App Lock on, you unlock first. '
        'You can also drag a choice out to keep it on your Home Screen.',
  ),
  (
    title: 'Can I get a report of one month?',
    text:
        'Yes. Open Personal from Home, go to the month you want, and tap Monthly report. Choose PDF to read, print or send it, or Spreadsheet for Excel or Google Sheets. '
        'It has real amounts and the names of people you lent to or borrowed from, so keep it private.',
  ),
  (
    title: 'Can it remind me before a subscription renews?',
    text:
        'Yes. On the Subscriptions page, under Reminders, choose 1, 3 or 7 days before, and a time. It is a notification on this phone, and works without internet. '
        'If it comes late or not at all, allow Rupolog to run in the background in your phone’s battery settings. After adding a subscription on the website, open the phone app once.',
  ),
  (
    title: 'How do I make it dark?',
    text: 'In Account, under Settings, choose Dark next to Appearance. Or let it follow what your device is set to. Each device remembers its own choice.',
  ),
  (
    title: 'How do I lock the app?',
    text: 'In the phone app, turn on App Lock in Account. It uses the fingerprint, face or screen lock of your phone. On the website, turn on Passcode there and choose 6 digits.',
  ),
  (
    title: 'How do I give Rupolog to a friend?',
    text: 'Open Account and tap Share with friends. It sends the app file, which they open on an Android phone to install. Your records are not in it.',
  ),
  (
    title: 'Do I need an account?',
    text: 'You can look around without one. To save something, sign in with your Google account, so that your records are kept and come back on a new phone.',
  ),
  (
    title: 'How do I put the website on my Home Screen?',
    text:
        'On an iPhone, open rupolog.web.app in Safari, tap Share, then Add to Home Screen. '
        'On an Android phone, open the menu in Chrome and tap Add to Home screen. You may have to sign in there once more.',
  ),
  (
    title: 'Can I get a copy of my records?',
    text: 'Yes. Open Account and tap Download my records. The file opens in Excel or Google Sheets. It is not locked, so keep it somewhere private.',
  ),
  (
    title: 'Is it safe on a shared computer?',
    text:
        'When you sign in at rupolog.web.app, leave This is my own device off. Closing the page then signs you out and leaves no copy of your records. '
        'If you turned it on, sign out in Account when you finish.',
  ),
  (
    title: 'How do I delete my account?',
    text: 'Open Account and tap Delete account at the bottom. Everything is erased for ever, so download your records first if you still need them.',
  ),
];

/// Questions about what a browser does not have.
const phoneOnly = {
  'How do I add a payment from PhonePe, Paytm or Google Pay?',
  'Why is the amount red?',
  'How do I give Rupolog to a friend?',
  'How do I add a widget?',
  'Is there a faster way to add something?',
  'Can it remind me before a subscription renews?',
};

const aboutText =
    'Rupolog keeps your spending, and who owes whom, in one calm place.\n\n'
    'It is a free app made by Ayus Das, for personal use and for friends. There are no ads.';

const privacyIntro =
    'In short: your records are yours. They are kept in your account so you can get them back, and they are not sold or used for ads. $_changed';
const privacy = <Passage>[
  (
    title: 'Who this is for',
    text:
        'Anyone aged 18 or over with a Google account can use Rupolog. It is run by Ayus Das, a private person in India, not a company. '
        'You can look around without signing in; nothing about you is saved until you do.',
  ),
  (
    title: 'What is saved',
    text:
        'From Google, when you sign in: your name, email address and profile picture.\n\n'
        'What you enter: expenses, loans, notes, budget, subscriptions, wishlist, UPI ID, a profile picture if you choose one, and the names and phone numbers of people you add.',
  ),
  (title: 'Phone contacts', text: 'Rupolog sees only the one contact you pick. It cannot read the rest.'),
  (
    title: 'Receipts',
    text:
        'A receipt you share is read on your phone. The picture is not sent anywhere and is deleted after reading. '
        'Only what you save is kept, with the payment’s number so the same receipt can be noticed twice.',
  ),
  (
    title: 'Where it is kept',
    text:
        'On your phone or in the browser you use, and in Google’s Firebase service, in a database in Mumbai, India. '
        'Google runs that service and handles technical details such as your internet address under its own privacy policy.',
  ),
  (
    title: 'In a browser',
    text:
        'If you say that it is your own device, you stay signed in and a copy of your records is kept in that browser until you sign out. '
        'If not, closing the page signs you out and leaves no copy. The page itself, and the parts Google needs for signing in, are loaded from Google.',
  ),
  (
    title: 'Updating the phone app',
    text:
        'Once a day when you open it, and when you tap Update the app, it asks GitHub for the newest version. GitHub then sees your internet address, as any website does, '
        'but nothing about you or your records.',
  ),
  (
    title: 'Why it is kept',
    text: 'Only to show you your own records, on any device you sign in to. You agree to this by signing in, and can end it at any time by deleting your account.',
  ),
  (
    title: 'Who can see it',
    text:
        'Other people who use Rupolog cannot see your records. Ayus Das, who runs the app, could technically see them in the database, '
        'and will look only if you ask for help or something is broken.',
  ),
  (title: 'What is not done', text: 'No ads, no selling of data, no tracking of how you use the app, and no reading of your messages or bank accounts.'),
  (
    title: 'Deleting your data',
    text:
        'You can delete any entry in the app. Signing out removes the copy on that phone or in that browser but keeps your account. '
        'To delete everything, open Account and tap Delete account. Your records and your Rupolog account are then erased at once and cannot be brought back. '
        'Your Google account itself is not touched.',
  ),
  (
    title: 'Your rights',
    text:
        'You can see, correct, download and delete everything that is saved about you, in the app itself. '
        'For help with that, a question or a complaint about privacy, write to $contactEmail. If someone else has saved your name or number, write there too.',
  ),
  (title: 'Changes', text: 'If this policy changes, the new one appears here with a new date.'),
];

const termsIntro = 'By using Rupolog you agree to these terms. Last changed on 30 December 2026.';
const terms = <Passage>[
  (
    title: 'What Rupolog is',
    text: 'A free notebook for your own spending and loans. It is not a bank, a payment app or a money lender, and it does not give financial advice.',
  ),
  (
    title: 'Your records',
    text: 'You are responsible for what you enter. Check amounts, above all those read from a receipt. A record here does not prove that anyone paid or owes money.',
  ),
  (title: 'Other people', text: 'Add someone’s name and number only for your own records and reminders. Be fair and polite when you remind them.'),
  (title: 'Who can use it', text: 'You must be 18 or over, and use your own Google account.'),
  (title: 'Your account', text: 'Keep your phone and Google account safe. Do not try to open anyone else’s records or harm the service.'),
  (
    title: 'No guarantee',
    text:
        'Rupolog is a personal project, given as it is. It can have mistakes, stop working for a while, or end one day. '
        'As far as the law allows, its maker is not responsible for money or records lost by using it. You can download a copy of your records at any time in Account.',
  ),
  (title: 'Law', text: 'These terms follow the laws of India.'),
  (title: 'Questions', text: 'Write to $contactEmail.'),
];
