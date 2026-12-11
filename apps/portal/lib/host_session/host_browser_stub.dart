/// Non-web builds never run inside the host web app.
bool isWebMountedAt(String path) => false;

String? readSessionStorage(String key) => null;

void openInPlace(String url) {}

bool get isServedByFirebaseHosting => false;

void onPageShown(void Function() callback) {}

void reloadPage() {}
