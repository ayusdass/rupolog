import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'colours.dart';
import 'device.dart';
import 'page.dart' if (dart.library.js_interop) 'page_web.dart';
import 'receipt.dart';
import 'renewals.dart';

/// The app opened as a web page, on an iPhone or a computer.
class Browser implements Device {
  @override
  bool get inBrowser => true;

  @override
  Future<Uint8List?> pickPicture() async =>
      (await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 256, maxHeight: 256, imageQuality: 80))?.readAsBytes();

  @override
  Future<bool> openLink(String link) async {
    try {
      return await launchUrl(Uri.parse(link), webOnlyWindowName: link.startsWith('http') ? '_blank' : '_self');
    } catch (_) {
      return false;
    }
  }

  /// WhatsApp's own web address opens its app on a phone and WhatsApp Web on a
  /// computer.
  @override
  Future<bool> openChat(Channel channel, String number, String message) => openLink(switch (channel) {
    Channel.whatsApp => 'https://wa.me/${number.substring(1)}?text=${Uri.encodeComponent(message)}',
    Channel.sms => smsLink(number, message),
  });

  @override
  Future<bool> saveCopy(String name, Uint8List bytes) async => download(name, bytes);

  @override
  Future<bool> readHidden() async => await SharedPreferencesAsync().getBool('hide_amounts') ?? false;
  @override
  Future<void> writeHidden(bool hidden) => SharedPreferencesAsync().setBool('hide_amounts', hidden);

  @override
  Future<bool> readSwipe() async => await SharedPreferencesAsync().getBool('swipe_to_edit') ?? true;
  @override
  Future<void> writeSwipe(bool on) => SharedPreferencesAsync().setBool('swipe_to_edit', on);

  @override
  Future<Appearance> readAppearance() => keptAppearance();
  @override
  Future<void> writeAppearance(Appearance a) async {
    await SharedPreferencesAsync().setString(appearanceKey, a.name);
    paintPage();
  }

  @override
  AddHome get homeScreen {
    if (onHomeScreen()) return AddHome.no;
    if (canAddToHomeScreen()) return AddHome.button;
    return switch (defaultTargetPlatform) {
      TargetPlatform.iOS => AddHome.iPhone,
      TargetPlatform.android => AddHome.menu,
      _ => AddHome.no,
    };
  }

  @override
  void addToHomeScreen() => askToAdd();
  static const _tip = 'home_tip_closed';
  @override
  Future<bool> readHomeTipClosed() async => await SharedPreferencesAsync().getBool(_tip) ?? false;
  @override
  Future<void> closeHomeTip() => SharedPreferencesAsync().setBool(_tip, true);

  // Here the lock is a passcode, which the locked page itself asks for.
  static const _minutes = 'passcode_minutes';
  @override
  Future<AuthResult> authenticate(String reason) async => AuthResult.cancelled;
  @override
  Future<String?> readCode() => SharedPreferencesAsync().getString(passcodeKey);
  @override
  Future<void> writeCode(String? kept) => kept == null ? SharedPreferencesAsync().remove(passcodeKey) : SharedPreferencesAsync().setString(passcodeKey, kept);
  @override
  Future<String> hashOf(String code, String salt) => slowHash(code, salt);
  @override
  Future<LockSetting> readLock() async => LockSetting(on: await readCode() != null, minutes: await SharedPreferencesAsync().getInt(_minutes) ?? 5);
  @override
  Future<void> writeLock(LockSetting s) => SharedPreferencesAsync().setInt(_minutes, s.minutes);

  // What follows is never offered in a browser.
  @override
  Future<String?> newestVersion() async => null; // the page is always the newest
  @override
  Future<String?> updateOn(String day) async => null;
  @override
  Future<void> updateLater(String day) async {}
  @override
  Future<({String name, String phone})?> pickContact() async => null;
  @override
  Future<bool> shareApp() async => false;
  @override
  void watchFront(void Function(bool front) changed) {}
  @override
  Future<void> hidePreview(bool hide) async {}
  @override
  Future<void> openSecuritySettings() async {}
  @override
  Future<bool> hasShared() async => false;
  @override
  Future<Shared?> takeShared() async => null;
  @override
  Future<String?> takeAsked() async => null;
  @override
  Future<void> showWidgets(Map<String, Object> facts) async {}
  @override
  Future<bool> readWidgetsHidden() async => false;
  @override
  Future<void> writeWidgetsHidden(bool hidden) async {}
  @override
  Future<Remind> readRemind() async => noRemind;
  @override
  Future<void> writeRemind(Remind r) async {}
  @override
  Future<bool> mayNotify() async => false;
  @override
  Future<void> keepReminders(List<Map<String, Object>> list) async {}
  @override
  Future<List<ReceiptLine>> readPicture(String path) async => const [];
  @override
  Future<void> leaveApp() async {}
}
