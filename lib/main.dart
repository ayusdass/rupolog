import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'device.dart';
import 'ledger.dart';
import 'lock.dart';
import 'look.dart';
import 'store.dart';

/// Placeholders for the local emulators, not secrets. Stage 5 replaces them
/// with a real project's configuration.
const _demo = FirebaseOptions(apiKey: 'demo', appId: '1:1:android:1', messagingSenderId: '1', projectId: 'demo-expense');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kReleaseMode) return runApp(const _Message('This build has no account service yet. Real sign-in arrives in stage 5.'));
  runApp(const _Message(null));
  try {
    final device = PhoneDevice(), lock = AppLock(device, await device.readLock());
    runApp(ExpenseApp(data: await connect(), today: () => isoDate(DateTime.now()), device: device, lock: lock));
  } catch (e) {
    debugPrint('Startup failed: ${e.runtimeType}');
    runApp(const _Message('Could not reach the test database. Start the Firebase emulators, then open the app again.'));
  }
}

/// Signs in to the local emulators on the computer running them.
Future<AppData> connect() async {
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(options: _demo);
    // 10.0.2.2 is how the Android virtual phone reaches its computer.
    final host = defaultTargetPlatform == TargetPlatform.android ? '10.0.2.2' : 'localhost';
    await FirebaseAuth.instance.useAuthEmulator(host, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
  }
  final auth = FirebaseAuth.instance;
  try {
    await auth.currentUser?.reload().timeout(const Duration(seconds: 5));
  } on FirebaseAuthException catch (e) {
    // The test accounts disappear when the emulators restart.
    if (e.code == 'user-not-found' || e.code == 'user-token-expired') await auth.signOut();
  } on TimeoutException {
    // Offline: keep the account and its saved records.
  }
  final user = auth.currentUser ?? (await auth.signInAnonymously().timeout(const Duration(seconds: 15))).user!;
  return AppData(FirebaseFirestore.instance, user.uid);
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
            child: text == null ? const CircularProgressIndicator() : Text(text!, textAlign: TextAlign.center, style: type(17)),
          ),
        ),
      ),
    ),
  );
}
