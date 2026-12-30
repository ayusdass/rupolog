import 'dart:js_interop';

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

/// Saves a text file, as if a download link was clicked.
bool download(String name, String text) {
  final address = URL.createObjectURL(Blob([text.toJS].toJS, BlobPropertyBag(type: 'text/csv;charset=utf-8')));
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
