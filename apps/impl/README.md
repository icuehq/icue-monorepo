# iCue Parent

![iCue logo](https://bitbucket.org/icueteam/icueschoolapp/src/main/assets/logo.png)

## Getting Started

## Google Maps API key

The key is never committed. Restrict it in Google Cloud Console to the Android
package name + SHA-1 and the iOS bundle ID, and use separate dev and prod keys.

**Android** — add to `android/local.properties` (gitignored):

```properties
MAPS_API_KEY=your_key_here
```

`~/.gradle/gradle.properties` or a `MAPS_API_KEY` environment variable also work
(checked in that order after `local.properties`). The manifest reads it as
`${mapsApiKey}`.

**iOS** — create `ios/Flutter/Secrets.xcconfig` (gitignored):

```text
MAPS_API_KEY = your_key_here
```

It reaches `Info.plist` as `GMSApiKey`, which `AppDelegate.swift` passes to
Google Maps. Avoid `//` in the value (xcconfig treats it as a comment).

Without a key the app still runs but map tiles stay blank. CI must write both
files from secrets before building. Run `flutter clean` after changing a key.

## Generate APK/Appbundle

### For generating the PROD builds

Generating the PROD appbundle:

```sh
flutter build appbundle --dart-define=ENVIRONMENT=PROD --flavor prod
```

Generating the PROD APK:

```sh
flutter build apk --dart-define=ENVIRONMENT=PROD --flavor prod
```

### For generating the DEV builds

Generating the DEV appbundle:

```sh
flutter build appbundle --dart-define=ENVIRONMENT=DEV --flavor dev
```

Generating the DEV APK:

```sh
flutter build apk --dart-define=ENVIRONMENT=DEV --flavor dev
```

### Build Runner CMD

```sh
dart run build_runner build --delete-conflicting-outputs
```
