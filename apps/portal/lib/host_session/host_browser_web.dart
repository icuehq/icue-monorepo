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

/// Runs [callback] whenever this tab shows the page again: brought back into
/// view, or restored from the back/forward cache (Back after leaving it).
void onPageShown(void Function() callback) {
  final document = _window['document']! as JSObject;
  document.callMethod<JSAny?>(
    'addEventListener'.toJS,
    'visibilitychange'.toJS,
    ((JSObject _) {
      final state = (document['visibilityState']! as JSString).toDart;
      if (state == 'visible') callback();
    }).toJS,
  );
  _window.callMethod<JSAny?>(
    'addEventListener'.toJS,
    'pageshow'.toJS,
    ((JSObject event) {
      // Also fired on the first load, when the session was just adopted.
      if ((event['persisted']! as JSBoolean).toDart) callback();
    }).toJS,
  );
}

/// Loads this page again from scratch.
void reloadPage() => _location.callMethod<JSAny?>('reload'.toJS);
