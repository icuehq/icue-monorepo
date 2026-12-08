# portal

Web app for Inventory and Library.

## Road alignment key

Route road alignment needs a Google Roads API key (restricted to the Roads API
and the portal's HTTP referrers). Never commit it:

```sh
cp env.example.json env.json   # then put the key in env.json (gitignored)
flutter run -d chrome --web-port=5556 --dart-define-from-file=env.json
flutter build web --base-href /f/ --dart-define-from-file=env.json
```

The VS Code `portal` launch configs and the root `melos run build:web:*` / deploy scripts pass `--dart-define-from-file=env.json` for you, so `apps/portal/env.json` must exist (the build fails without it; use an empty key to skip alignment).

Without a key, road alignment shows a "not set up in this build" message.
