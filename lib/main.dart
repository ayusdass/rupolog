import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'browser.dart';
import 'device.dart';
import 'ledger.dart';
import 'lock.dart';
import 'look.dart';
import 'page.dart' if (dart.library.js_interop) 'page_web.dart';
import 'root.dart';
import 'session.dart';
import 'start.dart';
import 'store.dart';

/// Placeholders for the local emulators, not secrets.
const _demo = FirebaseOptions(apiKey: 'demo', appId: '1:1:android:1', messagingSenderId: '1', projectId: 'demo-expense');

/// The real project's settings. They identify the project and are not secret: the database rules protect the records.
const _real = FirebaseOptions(
  apiKey: 'AIzaSyBrzs1gdMmmUz4yfWfG2oPwCLKPJxVh8zE',
  appId: '1:1059637096853:android:07eda4b919a0339eaf069c',
  messagingSenderId: '1059637096853',
  projectId: 'rupolog-eb04e',
);

const _realWeb = FirebaseOptions(
  apiKey: 'AIzaSyAtRXy85oIjadioETAA6TtyUUjVUuIQYAU',
  appId: '1:1059637096853:web:8cac3f925e90c83aaf069c',
  messagingSenderId: '1059637096853',
  projectId: 'rupolog-eb04e',
  authDomain: 'rupolog-eb04e.firebaseapp.com',
);
const _webClientId = '1059637096853-7k2jebkrer8fiviobkp3sf803i8kqim2.apps.googleusercontent.com';

/// Development builds use the local emulators and made-up accounts.
const testDatabase = bool.fromEnvironment('TEST_DATABASE', defaultValue: !kReleaseMode);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _start();
}

Future<void> _start() async {
  final Device device = kIsWeb ? Browser() : PhoneDevice();
  try {
    appearance.value = await device.readAppearance();
  } catch (e) {
    debugPrint('Reading the appearance failed: ${e.runtimeType}'); // light, then
  }
  runApp(const _Message(null));
  try {
    final (accounts, setting) = await persistently(() async {
      final accounts = await connect();
      // Read after connecting, which forgets the passcode of someone signed out.
      return (accounts, await device.readLock());
    });
    runApp(
      Root(
        accounts: accounts,
        open: openData,
        today: () => isoDate(DateTime.now()),
        device: device,
        lock: AppLock(device, setting),
        deleted: cameBackDeleted(),
      ),
    );
  } catch (_) {
    runApp(const _Message('The app could not start.'));
  }
}

AppData openData(Account? account) => account == null ? AppData.guest(FirebaseFirestore.instance) : AppData(FirebaseFirestore.instance, account.uid);

var _connected = false;

/// Can be called again if it failed part of the way.
Future<Accounts> connect() async {
  if (!_connected) {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: testDatabase
            ? _demo
            : kIsWeb
            ? _realWeb
            : _real,
      );
    }
    if (testDatabase) {
      // 10.0.2.2 is how the Android virtual phone reaches its computer.
      final host = defaultTargetPlatform == TargetPlatform.android && !kIsWeb ? '10.0.2.2' : 'localhost';
      await FirebaseAuth.instance.useAuthEmulator(host, 9099);
      if (!kIsWeb) FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
    }
    final nobody = FirebaseAuth.instance.currentUser == null;
    if (kIsWeb) {
      // The database must not start here: signing in settles whether it may
      // keep a copy.
      if (nobody) {
        removeCopy(testDatabase ? _demo.projectId : _realWeb.projectId);
        await SharedPreferencesAsync().remove(passcodeKey);
      }
      FirebaseAccounts.keepCopy(!nobody && await FirebaseAccounts.keptHere(), test: testDatabase);
    } else if (nobody) {
      // Left behind if a sign-out was stopped halfway.
      await FirebaseFirestore.instance.clearPersistence().catchError((Object e) => debugPrint('Clearing failed: ${e.runtimeType}'));
    }
    _connected = true;
  }
  if (testDatabase) await _forgetLostTestAccount();
  return FirebaseAccounts(test: testDatabase, serverClientId: _webClientId);
}

/// The test accounts disappear when the emulators restart.
Future<void> _forgetLostTestAccount() async {
  final auth = FirebaseAuth.instance;
  try {
    await auth.currentUser?.reload().timeout(const Duration(seconds: 5));
  } on FirebaseAuthException catch (e) {
    if (e.code == 'user-not-found' || e.code == 'user-token-expired') await auth.signOut();
  } on TimeoutException {
    // Offline: keep the account and its saved records.
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);
  final String? text;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: appTheme(),
    home: Scaffold(
      body: Backdrop(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: text == null
                ? const CircularProgressIndicator()
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(text!, textAlign: TextAlign.center, style: type(17)),
                      const SizedBox(height: 18),
                      const PillButton(label: 'Try again', onTap: _start),
                    ],
                  ),
          ),
        ),
      ),
    ),
  );
}
