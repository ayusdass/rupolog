import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart';

@JS('location.replace')
external void _open(String address);
@JS('history.replaceState')
external void _rename(JSAny? state, String title, String address);

/// Starts the app afresh. In a browser the database cannot be used again after
/// its copy of the records is removed.
void loadPageAgain({bool deleted = false}) => _open(deleted ? '/?deleted' : '/');

/// Whether the page was loaded again because an account was deleted. True once.
bool cameBackDeleted() {
  if (!Uri.base.queryParameters.containsKey('deleted')) return false;
  _rename(null, '', '/');
  return true;
}

/// Makes bytes smaller, in the way a PDF can undo.
Future<Uint8List> squeeze(Uint8List bytes) async {
  final how = CompressionStream('deflate');
  final small = Blob([bytes.toJS].toJS).stream().pipeThrough(ReadableWritablePair(readable: how.readable, writable: how.writable));
  return (await Response(small).arrayBuffer().toDart).toDart.asUint8List();
}

/// Saves a file, as if a download link was clicked.
bool download(String name, Uint8List bytes) {
  final address = URL.createObjectURL(Blob([bytes.toJS].toJS, BlobPropertyBag(type: name.endsWith('.pdf') ? 'application/pdf' : 'text/csv;charset=utf-8')));
  HTMLAnchorElement()
    ..href = address
    ..download = name
    ..click();
  URL.revokeObjectURL(address);
  return true;
}

/// Deletes the records a browser kept, without starting the database. Used when
/// nobody is signed in: another tab may have had them open at sign-out.
void removeCopy(String projectId) => window.self.indexedDB.deleteDatabase('firestore/[DEFAULT]/$projectId/main');

/// The browser's own PBKDF2, slow on purpose.
Future<String> slowHash(String code, String salt) async {
  final subtle = window.crypto.subtle;
  final key = await subtle.importKey('raw', utf8.encode(code).toJS, 'PBKDF2'.toJS, false, ['deriveBits'.toJS].toJS).toDart;
  final how = _Pbkdf2(name: 'PBKDF2', salt: utf8.encode(salt).toJS, iterations: 600000, hash: 'SHA-256');
  final bits = await subtle.deriveBits(how, key, 256).toDart;
  return base64Encode(Uint8List.view(bits.toDart));
}

extension type _Pbkdf2._(JSObject _) implements JSObject {
  external factory _Pbkdf2({String name, JSUint8Array salt, int iterations, String hash});
}

/// Makes the page behind the app light or dark. index.html does the same before
/// the app has opened.
@JS('rupologPaint')
external void paintPage();

/// Whether the website was opened from the Home Screen, like an app.
bool onHomeScreen() => window.matchMedia('(display-mode: standalone)').matches || (_standalone ?? false);
@JS('navigator.standalone')
external bool? get _standalone;

/// Some browsers offer to add the page themselves. index.html keeps that offer.
@JS('rupologAdd')
external _Offer? get _offer;
@JS('rupologAdd')
external set _offer(_Offer? o);
bool canAddToHomeScreen() => _offer != null;
void askToAdd() {
  _offer?.prompt();
  _offer = null;
}

extension type _Offer._(JSObject _) implements JSObject {
  external void prompt();
}
