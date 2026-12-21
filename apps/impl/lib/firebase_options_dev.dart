// Config for the `icueadmin-dev` Firebase project.
// TEMPORARY: reuses the icueadmin dev app ids until the parent dev apps
// (Android com.icue.parent.impl.dev, iOS com.thoughtniques.icue.dev) are
// registered there. Then regenerate with:
//   flutterfire configure --project=icueadmin-dev --out=lib/firebase_options_dev.dart \
//     --android-package-name=com.icue.parent.impl.dev \
//     --ios-bundle-id=com.thoughtniques.icue.dev
// ignore_for_file: type=lint
import 'package:icue_firebase/icue_firebase.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyDOrnL_ILQo0U6hQxEa6UPIeOziZn3GwSc',
    appId: '1:483508933555:web:1d2ade2818b6c2534771c6',
    messagingSenderId: '483508933555',
    projectId: 'icueadmin-dev',
    authDomain: 'icueadmin-dev.firebaseapp.com',
    storageBucket: 'icueadmin-dev.firebasestorage.app',
    measurementId: 'G-PCEKBYF4T2',
  );

  // TEMPORARY: the `icueadmin` (prod) project, because the dev backend sends
  // push with its credentials. Restore these blocks,
  // android/app/src/dev/google-services.json and
  // ios/config/dev/GoogleService-Info.plist once it uses `icueadmin-dev`.
  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBxwHkHassOzRhz9haVrJhlHcmKygGkx0Q',
    appId: '1:682367186948:android:3ced6ec08ced7751b81d51',
    messagingSenderId: '682367186948',
    projectId: 'icueadmin',
    storageBucket: 'icueadmin.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyD5N-IPU0OBIUiCDEYFfEkd9LgDO_zIPjc',
    appId: '1:682367186948:ios:ba354d7f73d96b90b81d51',
    messagingSenderId: '682367186948',
    projectId: 'icueadmin',
    storageBucket: 'icueadmin.firebasestorage.app',
    iosBundleId: 'com.thoughtniques.icue.dev',
  );
}
