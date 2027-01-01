import 'dart:io';
import 'dart:typed_data';

/// Only a browser has a page to load again. See page_web.dart.
void loadPageAgain({bool deleted = false}) {}

bool cameBackDeleted() => false;

bool download(String name, Uint8List bytes) => false;

/// Makes bytes smaller, in the way a PDF can undo.
Future<Uint8List> squeeze(Uint8List bytes) async => Uint8List.fromList(zlib.encode(bytes));

void removeCopy(String projectId) {}

bool onHomeScreen() => false;

bool canAddToHomeScreen() => false;

void askToAdd() {}

void paintPage() {}

Future<String> slowHash(String code, String salt) => throw UnsupportedError('only in a browser');
