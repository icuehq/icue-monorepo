import 'dart:js_interop';
import 'dart:js_interop_unsafe';

JSObject get _window => globalContext;

JSObject get _location => _window['location']! as JSObject;

/// Whether the page is served under [path].
bool isWebMountedAt(String path) =>
    (_location['pathname']! as JSString).toDart.startsWith(path);

/// Whether the page is opened directly on its Firebase Hosting URL (not
/// through the host web app's reverse proxy).
bool get isServedByFirebaseHosting {
  final host = (_location['hostname']! as JSString).toDart;
  return host.endsWith('.web.app') || host.endsWith('.firebaseapp.com');
}

/// The sessionStorage value for [key], shared with same-origin pages of this tab.
String? readSessionStorage(String key) =>
    (_window['sessionStorage']! as JSObject)
        .callMethod<JSString?>('getItem'.toJS, key.toJS)
        ?.toDart;

/// Navigates this tab to [url].
void openInPlace(String url) =>
    _location.callMethod<JSAny?>('assign'.toJS, url.toJS);
