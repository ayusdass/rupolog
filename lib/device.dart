import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_native_contact_picker/flutter_native_contact_picker.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'about.dart';
import 'colours.dart';
import 'receipt.dart';
import 'renewals.dart';

enum Channel {
  whatsApp('WhatsApp'),
  sms('SMS');

  const Channel(this.label);
  final String label;
}

enum AuthResult { ok, cancelled, failed, lockedOut, notSetUp }

/// App Lock on this phone. [minutes] is how long the app may be left.
class LockSetting {
  const LockSetting({this.on = false, this.minutes = 0});
  final bool on;
  final int minutes;
}

/// What another app shared: some text, or a private copy of a picture.
typedef Shared = ({String text, String? picture});

/// Everything the app asks of the phone itself.
/// How this browser can put the website on the Home Screen. [no] also when it
/// is already opened from there.
enum AddHome { no, button, iPhone, menu }

/// Kept as the word itself, which web/index.html reads too.
const appearanceKey = 'appearance';
Future<Appearance> keptAppearance() async => Appearance.values.asNameMap()[await SharedPreferencesAsync().getString(appearanceKey)] ?? Appearance.light;

/// Opens a text message filled in. Apple's Messages wants & before the text,
/// all others ?. In a browser too, where the device is the visitor's.
String smsLink(String number, String message) {
  final apple = defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS;
  return 'sms:$number${apple ? '&' : '?'}body=${Uri.encodeComponent(message)}';
}

/// Where a browser keeps its passcode, never as typed.
const passcodeKey = 'passcode';

abstract interface class Device {
  /// A browser has no App Lock, contacts, receipts from other apps or app file
  /// to pass on, so the app does not offer them there.
  bool get inBrowser;

  /// The one contact the user picks, or null when they back out.
  Future<({String name, String phone})?> pickContact();

  /// A small copy of the one picture the user picks, or null when they back out.
  Future<Uint8List?> pickPicture();

  /// Opens the other app with the message filled in. The user sends it there.
  /// False when that app cannot be opened.
  Future<bool> openChat(Channel channel, String number, String message);

  /// Opens a web page in the browser or the shop's own app.
  Future<bool> openLink(String link);

  /// The newest version of the phone app on GitHub, or null if it cannot be
  /// found out now.
  Future<String?> newestVersion();

  /// The same, but asks only once a day. Null on a day put off by [updateLater].
  Future<String?> updateOn(String day);
  Future<void> updateLater(String day);

  /// Offers a copy of this app to another app, such as WhatsApp, to send.
  Future<bool> shareApp();

  /// Hands over a file with the user's records, a PDF or a spreadsheet by its
  /// name, to keep where they like.
  Future<bool> saveCopy(String name, Uint8List bytes);

  /// The phone's own fingerprint, face or screen lock check.
  Future<AuthResult> authenticate(String reason);

  /// Calls [changed] when another app or recent apps comes in front, and when
  /// this one is back. A screenshot or the notification panel does not count.
  void watchFront(void Function(bool front) changed);

  /// Keeps the app's contents out of the recent-apps screen.
  Future<void> hidePreview(bool hide);
  Future<void> openSecuritySettings();

  /// Whether another app has shared something not yet taken.
  Future<bool> hasShared();

  /// The next thing shared to the app, or null.
  Future<Shared?> takeShared();

  /// What a widget, an app icon shortcut or a reminder was tapped for, once: 'out',
  /// 'in', 'lent', 'any' or 'renewals'.
  Future<String?> takeAsked();

  /// Gives the Home Screen widgets their texts. See home_widgets.dart.
  Future<void> showWidgets(Map<String, Object> facts);

  /// Whether they show dots for amounts, whatever the app itself shows.
  Future<bool> readWidgetsHidden();
  Future<void> writeWidgetsHidden(bool hidden);

  /// When to tell about subscriptions, on this phone only.
  Future<Remind> readRemind();
  Future<void> writeRemind(Remind r);

  /// Whether notifications are allowed. Asks for it the first time.
  Future<bool> mayNotify();

  /// Replaces the notifications still to come. See renewals.dart.
  Future<void> keepReminders(List<Map<String, Object>> list);

  /// The text in a shared picture, which is then deleted. Empty if unreadable.
  Future<List<ReceiptLine>> readPicture(String path);

  /// Goes to the home screen, keeping the app as it is.
  Future<void> leaveApp();
  Future<LockSetting> readLock();

  /// Whether amounts are shown as dots on this phone.
  Future<bool> readHidden();
  Future<void> writeHidden(bool hidden);

  /// Whether holding and swiping a transaction edits it, on this device.
  Future<bool> readSwipe();
  Future<void> writeSwipe(bool on);
  Future<void> writeLock(LockSetting s);

  /// Light unless chosen otherwise, on this device only.
  Future<Appearance> readAppearance();
  Future<void> writeAppearance(Appearance a);

  AddHome get homeScreen;
  void addToHomeScreen();
  Future<bool> readHomeTipClosed();
  Future<void> closeHomeTip();

  /// What is kept about the website's passcode, or null without one.
  Future<String?> readCode();
  Future<void> writeCode(String? kept);

  /// Slow on purpose, against guessing.
  Future<String> hashOf(String code, String salt);
}

class PhoneDevice implements Device {
  static const _native = MethodChannel('expensetracker/device');

  @override
  bool get inBrowser => false;

  @override
  Future<({String name, String phone})?> pickContact() async {
    final c = await FlutterNativeContactPicker().selectPhoneNumber();
    return c == null ? null : (name: c.fullName ?? '', phone: c.selectedPhoneNumber ?? c.phoneNumbers?.firstOrNull ?? '');
  }

  @override
  Future<Uint8List?> pickPicture() async {
    final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 256, maxHeight: 256, imageQuality: 80);
    if (f == null) return null;
    try {
      return await f.readAsBytes();
    } finally {
      await File(f.path).delete().catchError((Object _) => File(f.path));
    }
  }

  @override
  Future<bool> openLink(String link) async {
    try {
      return await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  @override
  Future<String?> newestVersion() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final ask = await client.getUrl(Uri.parse(newestRelease));
      final answer = await ask.close().timeout(const Duration(seconds: 8));
      if (answer.statusCode != 200) return null;
      return releaseVersion(jsonDecode(await answer.transform(utf8.decoder).join().timeout(const Duration(seconds: 8))));
    } catch (e) {
      debugPrint('Looking for an update failed: ${e.runtimeType}');
      return null;
    } finally {
      client.close(force: true);
    }
  }

  @override
  Future<String?> updateOn(String day) async {
    final kept = SharedPreferencesAsync();
    if (await kept.getString('update_later') == day) return null;
    if (await kept.getString('update_day') != day) {
      final v = await newestVersion();
      if (v != null) {
        await kept.setString('update_version', v);
        await kept.setString('update_day', day);
      }
    }
    return kept.getString('update_version');
  }

  @override
  Future<void> updateLater(String day) => SharedPreferencesAsync().setString('update_later', day);

  @override
  Future<bool> openChat(Channel channel, String number, String message) async {
    final text = Uri.encodeComponent(message);
    final link = switch (channel) {
      Channel.whatsApp => 'whatsapp://send?phone=${number.substring(1)}&text=$text',
      Channel.sms => smsLink(number, message),
    };
    try {
      return await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> shareApp() async {
    try {
      return await _native.invokeMethod<bool>('shareApp') ?? false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> saveCopy(String name, Uint8List bytes) async {
    try {
      return await _native.invokeMethod<bool>('saveCopy', {'name': name, 'bytes': bytes}) ?? false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<AuthResult> authenticate(String reason) async {
    try {
      final ok = await LocalAuthentication().authenticate(localizedReason: reason);
      return ok ? AuthResult.ok : AuthResult.failed;
    } on LocalAuthException catch (e) {
      return switch (e.code) {
        LocalAuthExceptionCode.noCredentialsSet ||
        LocalAuthExceptionCode.noBiometricsEnrolled ||
        LocalAuthExceptionCode.noBiometricHardware => AuthResult.notSetUp,
        LocalAuthExceptionCode.temporaryLockout || LocalAuthExceptionCode.biometricLockout => AuthResult.lockedOut,
        LocalAuthExceptionCode.userCanceled ||
        LocalAuthExceptionCode.systemCanceled ||
        LocalAuthExceptionCode.userRequestedFallback ||
        LocalAuthExceptionCode.timeout => AuthResult.cancelled,
        _ => AuthResult.failed,
      };
    } on PlatformException {
      return AuthResult.failed;
    }
  }

  @override
  void watchFront(void Function(bool front) changed) => _native.setMethodCallHandler((call) async {
    if (call.method == 'front') changed(call.arguments as bool);
  });

  @override
  Future<void> hidePreview(bool hide) => _native.invokeMethod('hidePreview', hide);
  @override
  Future<void> leaveApp() => _native.invokeMethod('leaveApp');
  @override
  Future<void> openSecuritySettings() => _native.invokeMethod('openSecuritySettings');

  @override
  Future<bool> hasShared() async => await _native.invokeMethod<bool>('hasShared') ?? false;

  @override
  Future<Shared?> takeShared() async {
    final s = await _native.invokeMapMethod<String, String>('takeShared');
    return s == null ? null : (text: s['text'] ?? '', picture: s['picture']);
  }

  @override
  Future<String?> takeAsked() => _native.invokeMethod<String>('takeAsked');
  @override
  Future<void> showWidgets(Map<String, Object> facts) => _native.invokeMethod('widgets', facts);
  @override
  Future<bool> readWidgetsHidden() async => await SharedPreferencesAsync().getBool('widgets_hidden') ?? false;
  @override
  Future<void> writeWidgetsHidden(bool hidden) => SharedPreferencesAsync().setBool('widgets_hidden', hidden);

  @override
  Future<Remind> readRemind() async {
    final kept = SharedPreferencesAsync();
    return (days: await kept.getInt('remind_days') ?? noRemind.days, minutes: await kept.getInt('remind_minutes') ?? noRemind.minutes);
  }

  @override
  Future<void> writeRemind(Remind r) async {
    final kept = SharedPreferencesAsync();
    await kept.setInt('remind_days', r.days);
    await kept.setInt('remind_minutes', r.minutes);
  }

  @override
  Future<bool> mayNotify() async => await _native.invokeMethod<bool>('mayNotify') ?? false;
  @override
  Future<void> keepReminders(List<Map<String, Object>> list) => _native.invokeMethod('reminders', jsonEncode(list));

  @override
  Future<List<ReceiptLine>> readPicture(String path) async {
    final file = File(path);
    try {
      return await _read(await file.readAsBytes());
    } catch (e) {
      debugPrint('Reading a picture failed: ${e.runtimeType}');
      return const [];
    } finally {
      try {
        await file.delete();
      } on FileSystemException {
        // Already gone.
      }
    }
  }

  static Future<List<ReceiptLine>> _read(Uint8List bytes) async {
    const most = 8000000; // pixels; plenty for a screenshot or a photo
    final codec = await instantiateImageCodecWithSize(
      await ImmutableBuffer.fromUint8List(bytes),
      getTargetSize: (w, h) {
        // Some small files unpack to more than the phone can hold.
        if (w * h > 8 * most) throw const FormatException('too large');
        return TargetImageSize(width: w * h > most ? (w * sqrt(most / (w * h))).floor() : null);
      },
    );
    final image = (await codec.getNextFrame()).image, width = image.width, height = image.height;
    final pixels = (await image.toByteData())!.buffer.asUint8List();
    image.dispose();
    codec.dispose();
    final reader = TextRecognizer();
    try {
      final found = await reader.processImage(InputImage.fromBitmap(bitmap: pixels, width: width, height: height));
      return [
        for (final block in found.blocks)
          for (final line in block.lines)
            ReceiptLine(
              line.text,
              left: line.boundingBox.left,
              top: line.boundingBox.top,
              right: line.boundingBox.right,
              bottom: line.boundingBox.bottom,
              afterSign: mayBeAmount(line.text) && line.elements.isNotEmpty ? shapesAfterSign(pixels, width, height, line.elements.last.boundingBox) : null,
            ),
      ];
    } finally {
      await reader.close();
    }
  }

  // Minutes when on; missing when off.
  static const _key = 'lockAfterMinutes';
  @override
  Future<bool> readHidden() async => await SharedPreferencesAsync().getBool('hide_amounts') ?? false;

  @override
  Future<void> writeHidden(bool hidden) => SharedPreferencesAsync().setBool('hide_amounts', hidden);

  @override
  Future<bool> readSwipe() async => await SharedPreferencesAsync().getBool('swipe_to_edit') ?? true;
  @override
  Future<void> writeSwipe(bool on) => SharedPreferencesAsync().setBool('swipe_to_edit', on);

  @override
  Future<LockSetting> readLock() async {
    final minutes = await SharedPreferencesAsync().getInt(_key);
    return LockSetting(on: minutes != null, minutes: minutes ?? 0);
  }

  @override
  Future<void> writeLock(LockSetting s) => s.on ? SharedPreferencesAsync().setInt(_key, s.minutes) : SharedPreferencesAsync().remove(_key);

  @override
  Future<Appearance> readAppearance() async {
    final a = await keptAppearance();
    await _tellPhone(a); // a phone set to dark would open a light app in black
    return a;
  }

  @override
  Future<void> writeAppearance(Appearance a) async {
    await SharedPreferencesAsync().setString(appearanceKey, a.name);
    await _tellPhone(a);
  }

  /// So that the opening screen matches.
  static Future<void> _tellPhone(Appearance a) => _native.invokeMethod('appearance', a.name);

  // The app is already there.
  @override
  AddHome get homeScreen => AddHome.no;
  @override
  void addToHomeScreen() {}
  @override
  Future<bool> readHomeTipClosed() async => true;
  @override
  Future<void> closeHomeTip() async {}

  // A phone has App Lock instead.
  @override
  Future<String?> readCode() async => null;
  @override
  Future<void> writeCode(String? kept) async {}
  @override
  Future<String> hashOf(String code, String salt) => throw UnsupportedError('no passcode on a phone');
}
