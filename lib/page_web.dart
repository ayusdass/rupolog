import 'dart:js_interop';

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
