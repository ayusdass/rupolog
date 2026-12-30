# Setting up the account service

**Done on 30 December 2026** for the project `rupolog-eb04e`, app ID `com.ayus.rupolog`, database in Mumbai, free plan. These steps are kept in case it must be done again.

This gives the app real Google sign-in and a private place to keep each person's records. It is free. Do not choose the "Blaze" plan and do not add a card.

You do these steps yourself, signed in to your own Google account. It takes about ten minutes.

**First, decide two things**

- **The app's name**, as friends will see it. It can be changed later.
- **The app ID**, a technical name such as `com.yourname.expenses`. It is not shown to anyone, and it cannot be changed later without everyone installing a new app.

**1. Create the project**

1. Open https://console.firebase.google.com and choose to create a project.
2. Give it the app's name. Friends may see it when they sign in.
3. Turn Google Analytics off. The app does not need it.

**2. Turn on Google sign-in**

1. Open **Authentication**, then **Get started**.
2. Under **Sign-in method**, choose **Google**, switch it on, pick your email as the support email, and save.

**3. Create the database**

1. Open **Firestore Database**, then **Create database**.
2. Location: **asia-south1 (Mumbai)**. It cannot be changed later.
3. Choose **production mode**, so nobody can read anything until the app's own rules are added.

**4. Add the Android app**

1. In **Project settings**, under **Your apps**, choose Android.
2. Enter the app ID.
3. Enter the SHA-1 fingerprint that Claude gives you. It tells Google which app may use the sign-in.
   The app for friends will be signed with its own key in stage 6. Its fingerprint must be added here too, or Google sign-in will not work for them.
4. Download `google-services.json` and tell Claude where it is. It holds settings, not passwords.

**Then Claude** puts the settings in the app, and asks you before adding the privacy rules to the project.

Whoever owns this project can technically see the records of everyone who uses the app. The sign-in screen says so.

## The permanent signing key

Made on 30 December 2026. It is in the folder `Rupolog-signing-key` in the owner's home folder, not in this project. The finished app is signed with it from version 1.4.0, and both its fingerprints are in the Firebase project. Without it nobody can update the app, so the owner keeps a copy somewhere else.

Versions up to 1.3 were signed with a test key. They must be removed before 1.4 can be installed; the records come back after signing in.
