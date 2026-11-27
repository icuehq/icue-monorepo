# iCue Parent

![iCue logo](https://bitbucket.org/icueteam/icueschoolapp/src/main/assets/logo.png)

## Getting Started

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
