/// Only a browser has a page to load again. See page_web.dart.
void loadPageAgain({bool deleted = false}) {}

bool cameBackDeleted() => false;

bool download(String name, String text) => false;

void removeCopy(String projectId) {}

bool onHomeScreen() => false;

bool canAddToHomeScreen() => false;

void askToAdd() {}

void paintPage() {}

Future<String> slowHash(String code, String salt) => throw UnsupportedError('only in a browser');
