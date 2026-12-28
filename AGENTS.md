# iCue agent instructions

## Keeping this file small

Edit it only when a change makes a line here wrong, or adds a security, business or
build rule someone could easily break without knowing it. Most changes need no edit.
Implementation details, UI behaviour, coding conventions already visible in the code
and history belong in code or `docs/`. Replace a rule rather than add an overlapping one.

`CLAUDE.md` imports this file. A scoped `AGENTS.md` needs a sibling `CLAUDE.md`
containing `@AGENTS.md`.

## Repository layout

Flutter/Dart Pub workspace managed with Melos. Every package is listed under
`workspace:` in the root `pubspec.yaml` and uses `resolution: workspace`.

- `apps/icueadmin` — the production admin app. Librarians and store managers use it.
- `apps/super_admin` — Android app for student face enrollment and identification.
- `apps/portal` — web app for Inventory and Library, served at `icuepro.com/f/` through a
  reverse proxy (keep `--base-href /f/` and the `/f/**` rewrite). There it has no login or
  logout of its own: it uses the Angular app's session (`lib/host_session/`). Modules shown
  come only from Node action items: no role checks and no `scopeTo`.
- `apps/impl` — the **Parent app** (the only app meant by that name). REST only, sends
  `Source=parentapp`, strings come from `packages/parent_l10n`. See `apps/impl/README.md`.
- `features/<name>` — one package per business domain. `features/library` is the package
  `school_library`.
- `packages/` — shared code. `icue_ui` is the single UI package.
- `firebase/` — Cloud Functions, Security Rules and indexes for Inventory and Library.
- `sdks/icue_sdk` — published live-tracking SDK for external apps. It depends on no app,
  feature or package except `bus_tracking_core`, and keeps wide dependency ranges.
  `bus_tracking_core` is published too and stays free of `icue_ui`, `parent_l10n` and
  `go_router`. Release only with `dart tool/release.dart` (`sdks/icue_sdk/RELEASING.md`).
- SDK docs live only in the sibling repo (`../icue-website/public/icue-sdk-docs.html` and
  `icue-sdk-beta-docs.html`). Update them when the SDK's public API or setup changes (beta-only
  changes go to the beta page). They are large: do not `@`-import or copy them here.

## Architecture rules

- Dependencies point downward: apps → features → packages. Feature-to-feature dependencies
  are limited to `auth` and `routes`. Apps import features only through their barrel file.
- A feature owns its models, services, providers, routes, UI and images, so a second app
  can mount it. Reusable widgets go in `icue_ui`. Inventory and Library follow this; other
  features still keep UI in the app until reworked.
- Inventory and Library UI must work on desktop web and phones, using the adaptive widgets
  in `icue_ui` (`IcueModuleShell`, `IcueAdaptiveList`, `showFormPage`), not per-screen width checks.
- Safe areas are handled once by `IcueAppSafeArea`; screens and sheets add none of their own.
- All HTTP goes through `api_client`.
- The API environment and Firebase project are chosen by `--dart-define=ENV=` (or `FLAVOR=`).
  Never hardcode environment URLs, and never point a dev build at the prod project.
- No backward compatibility: change APIs, contracts, schemas and indexes directly, delete
  what they replace and update callers in the same change.

## Inventory and Library rules

Design: `docs/inventory-library-technical-architecture.md`. Build state:
`docs/inventory-library-progress.md` (update it when finishing a phase).

**Data and writes**

- The branch is the tenant: data lives under `orgs/{orgId}/zones/{zoneId}/branches/{branchId}/`
  and token claims must match the path. Never share data across branches or add a `campusId`.
  Read branch collections only through `branchCollection()` or `CallableContext`.
- ERP people and departments are stored as IDs only. A Firebase uid is the ERP ID as a string.
- Most writes are client Firestore transactions guarded by `firestore.rules` (`StockWrites`,
  `ProcurementWrites`, `LibraryWrites`, `LoanWrites`, masters). Callables are used for assets,
  maintenance, bulk deletes and imports.
- Business records written by clients stamp `lastWrite` (who, action, reason, server time);
  the audit triggers build the audit log from it. Masters, balances and the ledger are not audited.
- Dates are Firestore `Timestamp`s, never strings; a calendar day is midnight India time
  (`dayTimestamp`, `readDay`).
- Overview figures are counters in `inventoryStats` / `libraryStats`, updated only by
  triggers; never query-count or recompute them on a schedule. Bulk book imports are
  counted once by `library.import.finish`.
- Shared collection names, statuses and fields come from `contracts/*.yaml`.

**Access**

- The Node module tile is the only gate (no sub-permissions). Parents are read-only.
- A librarian (role 43 without 4) is limited to libraries whose `librarianId` is theirs, a
  store manager (role 44 without 4) to stores whose `managerId` is theirs. Enforce it in
  `firestore.rules` and callables, not only in the UI. Store managers cannot create or edit
  stores. Gap: the maintenance job list and report are not yet narrowed.

**Business rules**

- Inventory categories, units and items belong to one store, fixed after creation, as is an
  item's tracking type.
- Issue requests are gated per top-level category (`requesterRoleIds`, `approvers`), and
  nobody approves or rejects their own. Keep `CategoryAccess` (Dart) in sync with
  `categoryRequester`/`categoryApprover` in `firestore.rules`.
- Units are never edited, only added and deleted. A unit or category that is in use cannot be
  deleted (checked by the app, not by `firestore.rules`).
- Purchases have no approval, vendors, orders or invoices: goods are bought offline and
  received on the request.
- Asset-tracked items are received as one `unregistered` asset per unit; only registered
  assets can be assigned, repaired, retired or tagged.

**Errors**

- Cloud Functions throw `HttpsError` with a message a school user can act on, and run through
  `logged()`, the only place errors are logged.

## Security boundaries

- Never commit secrets (keystores, `.p8`/`.pepk` keys, `passwords.txt`, `.env`, tokens), and
  never read, print or copy their contents.
- `AuthKey_*.p8`, `keystore.jks`, `private_key.pepk` and `passwords.txt` at the repo root are
  still tracked by git; the owner must rotate them and remove them from history.
- Do not log tokens, OTPs, phone numbers or face/biometric data.

## Commands

Run from the repo root after `dart pub get`.

**Do not build apps (`flutter build`, `flutter run`, Gradle, Xcode) unless the user asks.**
Verify with analyze and tests.

- `melos run lint` (no errors or warnings), `melos run format`, `melos run test`.
- `melos run firebase:test` — Functions and Rules tests. Deploys default to `icueadmin-dev`;
  prod needs `--project prod`.
- `melos run emulators` (`emulators:reset` wipes saved data). To run the app against them use
  the `icueadmin [Dev + Emulators · …]` launch configs.
- `melos run errors:check` — every `catch` reports (`reportError`/`logError`), rethrows or has
  `// errors:ok <reason>`.
- `melos run naming:check` — full words, no abbreviations, in Inventory and Library.
- `melos run gen` — after changing injectable annotations or adding a package module.
- `melos run gen:contracts` / `check:contracts` — after editing `contracts/*.yaml`.

Never hand-edit generated files (`*.g.dart`, `*.module.dart`, `injection.config.dart`,
`contracts.ts`).

## Code and testing

- Lints are in `analysis_options.yaml`; no `// ignore:` without a reason. Use package imports.
- `icue_ui` public classes are prefixed `Icue`, in `lib/src/<group>/icue_<name>.dart`.
- Show dates, times and money in Indian formats, only through the `icue_ui` extensions and
  `IcueDateField`.
- Screen files stay under 500 lines; split widgets into their own files.
- Do not write widget tests. Test unit, service, model and business logic in the owning
  package's `test/`.

## Git

- Branch from `main`; conventional commits with scope (`fix(icue_ui): ...`).

Final summaries include one of:

- `Instruction impact: reviewed; no instruction changes required.`
- `Instruction impact: updated <files> because <durable repository knowledge changed>.`
