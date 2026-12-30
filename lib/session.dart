import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'device.dart' show passcodeKey;
import 'page.dart' if (dart.library.js_interop) 'page_web.dart';
import 'store.dart';

class Account {
  const Account({required this.uid, required this.name, required this.email, this.picture = ''});
  final String uid, name, email;

  /// Where the Google account's picture is, or empty.
  final String picture;

  /// Some Google accounts have no name.
  String get label => name.isNotEmpty ? name : email;
}

enum SignInResult { ok, cancelled, offline, otherAccount, blocked, failed }

/// Who is signed in on this phone.
abstract interface class Accounts {
  /// The account now, then every change. Null when nobody is signed in.
  Stream<Account?> get current;

  /// Made-up accounts to sign in with instead of Google. Only for testing.
  List<String> get testNames;
  Future<SignInResult> signIn([String? testName]);

  /// Said before signing in. On a shared computer nothing is kept: closing the
  /// page signs out, and there is no copy of the records.
  Future<void> ownDevice(bool own);

  /// Whether every change has reached the account. False if that is not known
  /// within a few seconds.
  Future<bool> allSent();

  /// Also removes this phone's copy of the records.
  Future<void> signOut();

  /// Asks who is there again, which Google wants before deleting an account.
  Future<SignInResult> confirm();

  /// Deletes every record of the account, then the account. Throws if any of it
  /// could not be done. Soon after [confirm].
  Future<void> delete();
}

/// Who is signed in, for the screens inside the app.
class Session {
  const Session({required this.account, required this.accounts, required this.signOut, required this.delete});

  /// Null while nobody is signed in.
  final Account? account;
  final Accounts accounts;
  final Future<void> Function() signOut, delete;
}

class FirebaseAccounts implements Accounts {
  /// With [test], made-up accounts on the local emulators replace Google.
  FirebaseAccounts({this.test = false, this.serverClientId});
  final bool test;

  /// The project's web client ID, which Google sign-in needs on Android.
  final String? serverClientId;
  Future<void>? _ready;

  FirebaseAuth get _auth => FirebaseAuth.instance;
  FirebaseFirestore get _db => FirebaseFirestore.instance;

  @override
  Stream<Account?> get current => _auth.authStateChanges().map(
    (u) => u == null ? null : Account(uid: u.uid, name: u.displayName ?? '', email: u.email ?? '', picture: _sharp(u.photoURL ?? '')),
  );

  /// Google gives a very small picture unless asked.
  static String _sharp(String url) => url.replaceFirst(RegExp(r'=s\d+-c$'), '=s256-c');

  @override
  List<String> get testNames => test && !_asReal ? const ['Aarav', 'Meera'] : const [];

  /// For showing the real sign-in button with the made-up accounts.
  static const _asReal = bool.fromEnvironment('LOOK_REAL');

  static const _own = 'own_device';

  /// In a browser this must be settled before the database is first used.
  static void keepCopy(bool keep, {required bool test}) => FirebaseFirestore.instance.settings = Settings(
    persistenceEnabled: keep,
    webPersistentTabManager: keep ? const WebPersistentMultipleTabManager() : null,
    host: test ? 'localhost:8080' : null,
    sslEnabled: test ? false : null,
  );

  /// Whether to keep a copy for the account already signed in to this browser.
  static Future<bool> keptHere() async => await SharedPreferencesAsync().getBool(_own) ?? true;

  @override
  Future<void> ownDevice(bool own) async {
    if (!kIsWeb) return;
    keepCopy(own, test: test);
    await _auth.setPersistence(own ? Persistence.LOCAL : Persistence.SESSION);
    await SharedPreferencesAsync().setBool(_own, own);
  }

  @override
  Future<SignInResult> signIn([String? testName]) => _ask(testName ?? 'Aarav', _auth.signInWithCredential, _auth.signInWithPopup);

  @override
  Future<SignInResult> confirm() =>
      _ask(_auth.currentUser!.displayName ?? '', _auth.currentUser!.reauthenticateWithCredential, _auth.currentUser!.reauthenticateWithPopup);

  /// A browser uses Google's own window, [inWindow], instead of a token.
  Future<SignInResult> _ask(String testName, Future<void> Function(AuthCredential) use, Future<void> Function(AuthProvider) inWindow) async {
    try {
      if (kIsWeb && !test) {
        await inWindow(GoogleAuthProvider()..setCustomParameters({'prompt': 'select_account'}));
        return SignInResult.ok;
      }
      final token = test ? _testToken(testName) : await _googleToken();
      await use(GoogleAuthProvider.credential(idToken: token));
      return SignInResult.ok;
    } on GoogleSignInException catch (e) {
      debugPrint('Google sign-in stopped: ${e.code.name}');
      return e.code == GoogleSignInExceptionCode.canceled || e.code == GoogleSignInExceptionCode.interrupted ? SignInResult.cancelled : SignInResult.failed;
    } on FirebaseAuthException catch (e) {
      debugPrint('Sign-in failed: ${e.code}');
      return switch (e.code) {
        'network-request-failed' => SignInResult.offline,
        'user-mismatch' => SignInResult.otherAccount,
        'popup-closed-by-user' || 'cancelled-popup-request' || 'user-cancelled' => SignInResult.cancelled,
        'popup-blocked' => SignInResult.blocked,
        _ => SignInResult.failed,
      };
    } catch (e) {
      debugPrint('Sign-in failed: ${e.runtimeType}');
      return SignInResult.failed;
    }
  }

  Future<void> _start() => _ready ??= GoogleSignIn.instance.initialize(serverClientId: serverClientId);

  /// Only lets the next person choose an account. Trouble here must not keep
  /// anyone signed in.
  Future<void> _forgetGoogle() async {
    try {
      await _start();
      await GoogleSignIn.instance.signOut().timeout(const Duration(seconds: 5));
    } catch (e) {
      debugPrint('Google sign-out stopped: ${e.runtimeType}');
    }
  }

  Future<String?> _googleToken() async {
    await _start();
    return (await GoogleSignIn.instance.authenticate()).authentication.idToken;
  }

  /// Only the emulator accepts this.
  static String _testToken(String name) =>
      jsonEncode({'sub': name.toLowerCase(), 'name': name, 'email': '${name.toLowerCase()}@example.com', 'email_verified': true});

  @override
  Future<bool> allSent() async {
    try {
      await _db.waitForPendingWrites().timeout(const Duration(seconds: 4));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Only once signed out: until then it still guards the records.
  static Future<void> _forgetPasscode() async {
    if (kIsWeb) await SharedPreferencesAsync().remove(passcodeKey);
  }

  Future<void> _clearCopy() async {
    await _db.terminate();
    try {
      await _db.clearPersistence();
    } catch (_) {
      // Another tab still has it open, or there was none. It is cleared when the
      // page next opens.
      if (!kIsWeb) rethrow;
    }
  }

  /// The copy goes first: if this stops halfway, the user is still signed in
  /// and the records simply load again.
  @override
  Future<void> signOut() async {
    await _clearCopy();
    if (!test && !kIsWeb) await _forgetGoogle();
    await _auth.signOut();
    await _forgetPasscode();
    loadPageAgain();
  }

  @override
  Future<void> delete() async {
    final user = _auth.currentUser!;
    await AppData.erase(_db, user.uid);
    // In a browser the database is of no more use after this, so it goes last.
    if (!kIsWeb) await _clearCopy();
    await user.delete();
    if (kIsWeb) await _clearCopy();
    if (!test && !kIsWeb) await _forgetGoogle();
    await _forgetPasscode();
    loadPageAgain(deleted: true);
  }
}
