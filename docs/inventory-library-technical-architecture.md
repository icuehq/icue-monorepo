# Inventory & Library – Firebase Technical Architecture

**Status:** Draft for review  
**Source:** `docs/inventory-and-library-management-prd-frs.md` (FRS 1.0, baseline 1.1)  
**Firebase project:** `icueadmin` · **Region:** `asia-south1` (Mumbai) for Firestore, Storage and Functions · **Firestore:** `(default)` database, Standard edition, Native mode (Core operations only; no Pipelines, no MongoDB mode)

This document decides *how* the FRS is built. Functional behaviour stays defined by the FRS; section numbers like "FRS 10.8" refer to it.

---

## 1. Decisions at a glance

| # | Decision |
| --- | --- |
| D1 | Node issues a **Firebase custom token** after its own login; Flutter calls `signInWithCustomToken`. No second login. |
| D2 | Tenant = the **branch**: every branch behaves like its own school, so all data lives under `orgs/{orgId}/zones/{zoneId}/branches/{branchId}` (Node `OrganizationId` → `ZoneId` → `BranchId`). The token is issued for one active branch; a zone or corporate user switches branch by exchanging the token again. There is no `campusId`. |
| D3 | Roles come from Node. A Firestore permission map (role → permissions) per school makes the §12 matrix configurable. |
| D4 | **All writes go through callable Cloud Functions** (Admin SDK, transactions). Security Rules are read-only for clients, with one exception: the code-keyed masters (inventory categories, units, stores, items, variants; library libraries and categories) and inventory purchase requests (`ProcurementWrites`): plain client CRUD guarded only by the non-parent staff check, no validation, audit log, `requestId`, approver notification or branch check beyond the path match in rules; `counters` is client-writable for any non-parent staff user (PR/QT numbering). |
| D5 | Every transaction is an **append-only movement/event** plus a **balance/status** update in the same Firestore transaction. |
| D6 | Every mutating callable takes a client-generated `requestId`; replays return the first result (idempotency). |
| D7 | ERP records (students, staff, departments, roles, academic years) are fetched from **Node APIs by the client** and stored in Firestore **as IDs only**. Functions never call Node. |
| D8 | Notifications: Functions send FCM directly, through an outbox collection, to tokens stored in Firestore (registered alongside Node). |
| D9 | Teachers use `icueadmin`. Parents use the parent app (same `icueadmin` Firebase project, moving into this monorepo) and get **read-only** access to their wardStudentIds' records. Students never sign in. |
| D11 | Two Firebase projects: `icueadmin-dev` and `icueadmin` (prod), with dev/prod app flavors (§14). |
| D12 | Text search runs on a second **Enterprise-edition** Firestore database `search`, mirrored from `(default)` by a trigger and queried directly by web clients with Firestore Pipelines (§10). `(default)` stays Standard. |
| D10 | Code lives in `firebase/` (rules, indexes, functions) and `features/inventory`, `features/library` (Dart models/services/providers/UI and routes; apps only mount `inventoryRoutes()` / `libraryRoutes()`). |

---

## 2. Authentication bridge

```sh
Flutter ──login──▶ Node (/v2.0/login) ──▶ Node token
Flutter ──POST /v1.0/firebaseToken (Node token)──▶ Node
          Node: verify session, resolve user, firebase-admin createCustomToken(uid, claims)
Flutter ──signInWithCustomToken──▶ Firebase Auth ──▶ ID token (claims) used by Firestore/Storage/Functions
```

**Node endpoint (new, owned by the Node team):** `POST /v1.0/firebaseToken`, authenticated by the existing session token. Uses a service account for project `icueadmin`.

**UID:** the ERP user ID as a string, used as it is (for example `"884"`), with no prefix; the `personType` claim says whether it is staff, teacher or parent. Stable, so Firestore references survive re-login. Open point for Node: a staff `userId` and a parent `parentId` must never be equal, because both would map to one Firebase account.

**Custom claims** (must stay under 1000 bytes):

| Claim | Meaning | Example |
| --- | --- | --- |
| `orgId` | Organization (`OrganizationId`) | `8` |
| `zoneId` | Zone (`ZoneId`) | `147` |
| `branchId` | The active branch the token is issued for (`BranchId`) | `427` |
| `scope` | `branch`, `zone` or `org` (informational; rules match the path against the three IDs) | `"branch"` |
| `roleIds` | Node role IDs | `[4, 9]` |
| `personType` | Person type: `staff`, `teacher`, `parent` (students never sign in) | `"teacher"` |
| `personErpId` | ERP person ID (staff ID for staff/teachers) | `884` |
| `wardStudentIds` | Student IDs (parents only) | `[5521, 5522]` |

**Lifecycle**

- Flutter exchanges the token after every Node login and on app start when a Node session exists but Firebase has no user.
- Node logout → Flutter also calls `FirebaseAuth.signOut()`.
- Role/branch change in Node takes effect on next exchange. Node may call `revokeRefreshTokens(uid)` to force it immediately.
- Claims carry *identity*; *permissions* are resolved in Firestore (§3) so permission edits apply without re-issuing tokens.

**Flutter placement:** `features/auth` gains the exchange step inside the existing login/restore flow; `packages/icue_firebase` gains `firebase_auth`, `cloud_firestore`, `cloud_functions`, `firebase_storage`.

---

## 3. Authorization model

### 3.1 Permissions

Inventory and Library have no sub-permissions: the module's tile from Node (Inventory action 300, Library) is the only gate. Any non-parent staff user of the branch may do everything in a module; rules and callables check `personType != parent` (`staff()` in `firestore.rules` and `storage.rules`). `userAccess.inventoryAccess` (true for non-parent staff holding action 300) only selects who receives Inventory notifications.

Own records (teacher's loans, parent's wardStudentIds) need no permission; they are matched by `personErpId` / `wardStudentIds`. Parents (`personType == parent`) are **read-only**: no callable accepts a parent caller, and rules grant them reads on own-ward records only.

### 3.2 Where access is stored

- Access is not stored per school: Node's `getActionsByRole` Ids reach Functions as the `actionIds` token claim; see `docs/inventory-library-node-actions.md`.
- `orgs/{orgId}/zones/{zoneId}/branches/{branchId}/userAccess/{uid}` — resolved `{ inventoryAccess, scope, roleIds, personType, personErpId, wardStudentIds, updatedAt }` (`roleIds` for recompute, `personErpId`/`wardStudentIds` for notification recipients). Written by the `session.sync` callable after every sign-in (permission changes in Node apply at the next token exchange).

Rules read one `userAccess` doc per request (`get()` is cached within a request). Functions read the same doc, so rules and Functions can never disagree.

### 3.3 Scope checks

The branch is the scope: a document is reachable only through its path, and rules require the `orgId`, `zoneId` and `branchId` claims to equal the path's. There is no per-document campus field and no campus filter on queries. Library documents carry `libraryId`; a librarian (Node role 43 without role 4) works only in the libraries whose `libraries/{id}.librarianId` is their ERP ID (FRS 11.2 "assign librarians"): `LibraryService.scopeTo` narrows every read, `assignedOnly()`/`inLibrary()` in `firestore.rules` guard library, loan, copy, policy and category writes. Reads of other collections are narrowed in the client only. Inventory works the same way: a store manager (Node role 44 without role 4) works only in the stores whose `inventoryStores/{id}.managerId` is their ERP ID; `InventoryService.scopeTo` narrows stores, categories, units, items, issue requests, unavailable stock and assets, and `storeOnly()`/`inStore()` in `firestore.rules` guard store, master, balance, receipt, issue, return, adjustment, unavailable-stock and issue-request writes.

---

## 4. Firestore data model

All module data lives under the branch: `orgs/{orgId}/zones/{zoneId}/branches/{branchId}/<collection>/{docId}`. Inventory collections are prefixed `inv`, Library `lib`, so the modules share nothing except `config`, `userAccess`, `counters`, `auditLogs`, `outbox`, `imports`, `requests`.

Common fields on every document: `createdAt`, `createdBy` (uid), `updatedAt`, `status`.

**ERP references are IDs only** (D7): `personErpId`, `classId`, `departmentId`. Screens resolve names through the existing Node APIs, batching the IDs of the visible page. Consequences, accepted:

- The server trusts the ERP IDs it receives from users holding the operating permission; it cannot check that a student ID belongs to the school. Every such write is audited with the actor.
- Search by person name happens in Node (pick the person), then Firestore is queried by `personErpId`.
- Report exports run in Flutter (§9) so name columns can be filled from Node. Transactions also carry `transactionDate`, `financialYear` (financial year, derived from date: Apr–Mar, e.g. `2026-27`) — stamped once, never rewritten (FRS 13).

### 4.1 Shared

| Collection | Purpose |
| --- | --- |
| `config/{doc}` | `rolePermissions`, `inventorySettings` (expiry warning days, approval toggles), `librarySettings` (hold days, blocking rules) |
| `userAccess/{uid}` | Resolved permissions (§3.2) |
| `counters/{type_year}` | Sequential numbers: `PR/2026-27/000123`. Incremented inside the owning transaction. |
| `uniqueKeys/{kind_value}` | Uniqueness guard (library code, asset ID). Created in the same transaction as the record; existing key → `already-exists`. |
| `requests/{requestId}` | Idempotency: stored result of a completed callable, TTL 7 days. |
| `auditLogs/{id}` | `{actor, action, ref, before, after, reason, at}`. Function-written only (FRS 16). |
| `outbox/{eventKey}` | Pending notifications (§7). |
| `imports/{importId}` (+`rows`) | Import jobs (§9). |
| `devices/{uid}/tokens/{tokenHash}` | FCM tokens (§7.2). |

### 4.2 Inventory

| Collection | Key fields | Notes |
| --- | --- | --- |
| `inventoryCategories` | name, parentId, status | Subcategory = `parentId` set |
| `inventoryUnits` | code, name | Defaults seeded (FRS 10.4) |
| `inventoryItems` | name, categoryId, subcategoryId, stockUnit, purchaseUnits `[{unit, factor}]`, tracking `quantity | batch | asset`, variantAttrs, minLevel, reorderLevel, defaultPrice, defaultLocation, imagePath | `categoryHistory` via audit log |
| `inventoryItems/{id}/variants` | attrs `{size, color}`, sku, status | Uniforms etc. |
| `inventoryStores` | code, name, location, status | Department/location is a field on the store or balance |
| `inventoryBalances/{storeId__itemId__variantId__batchId}` | quantityAvailable, quantityReserved, quantityDamaged, quantityExpired, totalQuantityReceived, totalQuantityIssued, unitCost, value, batchNumber, manufacturingDate, expiryDate, isBelowReorderLevel | **The only stock balance.** One doc per store × item × variant × batch (`-` when not applicable). |
| `inventoryMovements` | type (`receive`, `issue`, `return`, `adjust`, `expire`, `damage`, `writeoff`, `restore`), balanceId, itemId, storeId, quantity (signed), bucket, refType, refId, unitCost | Append-only ledger. Never updated. |
| `inventoryIssueRequests` | lineItems `[{itemId, variantId, quantityRequested, quantityApproved, quantityIssued}]`, itemIds, requester, purpose, status, approval `{by, at, comment}` | FRS 10.8 |
| `inventoryIssues` | requestId, lineItems `[{balanceId, quantity}]`, recipient `{type, personErpId}`, issuedBy, recipientAck | One per issuance (partials allowed) |
| `inventoryReturns` | issueId, lineItems `[{balanceId, quantityUsable, quantityDamaged}]`, inspection | `quantityReturned ≤ issued − returned` |
| `inventoryAdjustments` | balanceId, before, delta, after, reason, evidence, approval | Immutable after `completed` |
| `inventoryUnavailableStock` | balanceId or assetId, quantity, reason, evidence, resolution, resolvedAt | FRS 10.12 register |
| `inventoryPurchaseRequests` | storeId, lineItems `[{itemId, variantId, quantity, received, damaged}]` (no prices), itemIds, priority, requiredDate, status `open → partially_received → received`, or `closed` by hand, history | No approval; arrivals are recorded on the request |
| `inventoryPurchaseOrders/{id}/revisions` | snapshot, changedBy, reason | Post-issue changes (FRS 10.16) |
| `inventoryAssets` | itemId, serialNumber, make, model, purchaseDate, price, warranty `{start, end}`, condition, storeId, status (FRS 10.19), activeAssignmentId, rfidTag, imagePath | One doc per physical object |
| `inventoryAssetAssignments` | assetId, assignee `{type: staff | student | department, personErpId}`, assignedAt, expectedReturn, conditionOut, ack, returnedAt, conditionIn | Top-level so parents/teachers can query their own |
| `inventoryMaintenanceJobs` | assetId, issue, priority, technician, cost, partsUsed `[{itemId, quantity}]`, status (FRS 10.20), nextServiceDate | Parts used create `issue` movements |

### 4.3 Library

| Collection | Key fields | Notes |
| --- | --- | --- |
| `libraries` | code, name, location, staffIds, contact, hours, status | |
| `libraryCategories` | code, name, parentId, status | Defaults seeded (FRS 11.3) |
| `libraryCatalogue` | title, subtitle, authors[], isbn10, isbn13, publisher, edition, year, language, categoryId, classIds[], classificationNumber, ddc, keywords, coverPath, status, identityKey | School-wide; shared across libraries |
| `libraryCopies` | catalogueId, libraryId, shelf, barcode, accessionNumber (optional, tracking only), rfidTag, bookId, price, source, condition, status (FRS 11.5 + `in_transit`), activeLoanId, heldReservationId | One doc per physical book |
| `libraryBooks` | type, catalogueId, quantity, libraryId, price, totalPrice, reference, barcodes | |
| `libraryMembers/{personErpId}` | memberType `STUDENT | EMPLOYEE`, personErpId, classId (students), category (policy key), libraryIds, start, end, status, activeLoans, blocked | Document ID is the ERP ID (unique across students and staff) → no duplicate members |
| `libraryBorrowingPolicies` | libraryId, memberType, categoryIds, maxBooks, loanDays, maxRenewals, fineType, fineAmount, graceDays, maxFine, status | Several per library and person type; a book's category (else its parent, else the catch-all with empty `categoryIds`) picks one; a category belongs to one active policy. |
| `libraryLoans` | personErpId, barcode, catalogueId, libraryId, issuedDate, dueDate, renewals[], policySnapshot, status `active | returned | lost`, returnedDate, condition, overdueDays | `policySnapshot` frozen at issue (FRS 11.8) |
| `libraryReservations` | personErpId, catalogueId, libraryId, status (FRS 11.12), createdAt, heldBarcode, fulfilledLoanId | Queue position is computed (count of earlier `waiting`), not stored |
| `libraryFines/{loanId__type}` | personErpId, loanId, type, fineCalculation, amount, waived, outstanding, status, waivers[] | Deterministic ID → fines cannot duplicate |
| `libraryIncidents` | kind `lost | damaged`, barcode, personErpId, severity, photos, charge, repairStatus, resolution | FRS 11.14 |
| `libraryTransfers` | fromLibraryId, toLibraryId, lineItems `[{barcode, received, condition}]`, status `requested | approved | dispatched | partially_received | received` | |

Parents and teachers read `libraryLoans`, `libraryFines`, `libraryReservations`, `inventoryAssetAssignments` where `memberErpId`/`assignee.personErpId` matches their claim, so those docs carry a flat `personErpId` field for rule and index use.

---

## 5. Cloud Functions

TypeScript, Node 22, `firebase-functions` v2, region `asia-south1`, input validation with `zod`. Every callable follows one wrapper:

1. Require auth and a non-parent caller; load `userAccess` (the branch comes from the token).
2. Validate input.
3. Check `requests/{requestId}`; return stored result if present.
4. Run one Firestore transaction: read state → enforce rules → write documents, movements, audit log, outbox entries, `requests/{requestId}`.
5. Return the result.

A failed transaction writes nothing (FRS 22 "no partial updates").

### 5.1 Callables

Names below are logical; they deploy as `<group>-<name>` (`session.sync` → `session-sync`, `inventory.item.upsert` → `inventory-item-upsert`) because function names cannot contain dots.

| Area | Callables |
| --- | --- |
| Session | `session.sync` |
| Settings | `config.setRolePermissions`, `inventory.setSettings`, `library.setSettings` |
| Inventory masters | `inventory.seedDefaults`. Categories, units, stores, items and variants are client Firestore writes (`firestore.rules`); the bulk importer reuses their server handlers internally. |
| Stock | Receive Stock, issue request submit/decide, issuing stock, acknowledging an issue, returns, stock adjustments, and unavailable-stock reports and resolutions are client transactions (`StockWrites`). `inventory.adjustment.approve` |
| Procurement | Purchase requests are created for one store by its staff (no approval), bought offline, and received on the request: `ProcurementWrites` save / receive / close are client Firestore writes; a receipt adds good units to the store's available stock at the item's default price and damaged units to its damaged stock in one transaction. Asset lines are received through `inventory.asset.receive` with `purchaseRequestId` (unregistered assets; damaged asset units are only counted on the request). There are no vendors, quotations, purchase orders, goods receipts or invoices. |
| Assets | `inventory.asset.register`, `inventory.asset.assign/return/transfer/setCondition/retire`, `inventory.maintenance.save/setStatus` |
| Library masters | Borrowing policies, libraries and categories are client Firestore writes. |
| Copies | `library.book.delete` (a never-borrowed title with its copies, acquisitions and title key; with `libraryId`, only its copies in that library), `library.copy.update/move`, `library.import.finish` (counts a bulk book import once, §9) |
| Members | `library.member.upsert/setStatus` |
| Circulation | Client transactions (`LoanWrites`): issue, return, renew, mark lost. Notices come from `notices.ts` triggers. |
| Reservations | Client transactions (`LoanWrites`): reserve, cancel. |
| Fines | Read-only. Fines never block borrowing; the issue desk lists the member's pending fines. A dismissed lost-copy incident waives its fine (`LoanWrites`). |
| Incidents | Client transactions (`LoanWrites`): report, resolve. |
| Transfers | `library.transfer.request/approve/dispatch/receive` |
| Files | `files.getUploadPath` (returns an authorised Storage path) |
| Import/Export | `import.validate`, `import.commit` |

### 5.2 Triggers and schedules

| Function | Trigger | Job |
| --- | --- | --- |
| `onRolePermissionsChange` | Firestore update on `config/rolePermissions` | Recompute `userAccess` for that school |
| `outboxSend` | Firestore create on `outbox/*` | Send FCM, mark sent / retry / drop dead tokens |
| `importWorker` | Task queue (`onTaskDispatched`) | Process 400-row chunks of a committed import |
| `dailyInventory` | `onSchedule` 06:00 Asia/Kolkata | Move expired batches to `quantityExpired`; near-expiry, warranty and maintenance-due notifications |
| `dailyLibrary` | `onSchedule` 07:00 Asia/Kolkata | Due-soon, overdue, membership-expiring notifications; finishes bulk book imports left `running` for 6 hours (`finishStaleImports`) |

Scheduled jobs are idempotent: notification keys are deterministic (§7.1), and expiry movements check current bucket values.

---

## 6. Critical business invariants

These are enforced in Functions transactions and covered by unit tests.

**Inventory**

- `quantityAvailable` never goes below 0. Issue and negative adjustments check it in the same transaction that decrements it.
- Expired batches (`expiryDate < today`) cannot be issued even before the daily job moves them, so the check doesn't depend on the job having run.
- Batch issue suggests FEFO (first-expiry-first-out); the user may override within non-expired batches.
- Purchase quantities convert to `stockUnit` via `purchaseUnits.factor` at receipt time; balances are only ever in stock units.
- Issue approval: one level; `quantityApproved ≤ available` at approval time, re-checked at issuance.
- Returns: per issue line, `returned ≤ issued`. Usable → `quantityAvailable`; damaged → `quantityDamaged` + `inventoryUnavailableStock` entry.
- Asset: `activeAssignmentId` set ⇒ cannot assign again. `retired`/`disposed` ⇒ cannot assign. Maintenance status drives asset status.
- Masters with history (`inventoryMovements` exist) cannot be deleted; only deactivated. Deactivated categories/items are rejected for new transactions.

**Library**

- Issue transaction: member active and not blocked; applicable policy exists (`libraryId + memberCategory`); `activeLoans < maxBooks`; category not restricted; copy `available` (or `reserved` with `heldReservationId` for this member); copy `activeLoanId` empty. Sets `activeLoanId`, `status=issued`, increments `activeLoans`.
- Due date = issue date + `loanDays` (from the frozen snapshot on renewal too).
- Renewal: `renewals < maxRenewals`; rejected if a `waiting` reservation exists for that catalogue in that library; overdue loans are never renewed.
- Return: only against `activeLoanId`; condition `good` → copy goes to the reservation queue or `available`; `damaged` → `damaged` + incident (never auto-available).
- Fine on return per `policySnapshot`: per-day `min((overdueDays − grace) × amount, maxFine)`, fixed, or none (tracking). Lost → replacement charge; damage → penalty. Fine doc ID `loanId__type` makes duplicates impossible.
- Waiver stores a reason and is audited.
- Reservation: one active reservation per member × catalogue (deterministic check in transaction); member's policy must allow it; queue ordered by `createdAt`.
- In-transit copies cannot be issued. Lost/withdrawn copies are never available again; replacements get new barcodes.

**Common**

- Unique codes via `uniqueKeys` in the same transaction.
- Completed transactions are immutable; corrections are new transactions (adjustment, reversal) that reference the original.

---

## 7. Notifications

### 7.1 Outbox

Business transactions write `outbox/{eventKey}` docs inside the same transaction, e.g. `lowstock__{balanceId}__{yyyy-mm-dd}`, `overdue__{loanId}__{yyyy-mm-dd}`. Because the key is deterministic, an existing event is skipped (read in the transaction, not `create`, which would abort the business write) → no repeated messages (FRS 23). Delivery creates `notifications/{eventKey__uid}` once per recipient, so retries never double-send. `outboxSend` resolves recipients (Inventory staff of the branch, or member/requester), loads tokens and sends via `sendEach`.

Recipients:

- **Role-based** (low stock → users in the branch with `inventory.stock.operate`): resolved from `userAccess`.
- **Person-based** (member, requester, assignee): resolved from `personErpId` / ward mapping.

Each outbox doc also keeps a `notifications` copy per recipient (`<branch>/notifications/{id}`) for an in-app inbox, readable by that user only.

### 7.2 Token management (Node + Firebase)

The device token is registered in **one client call** that writes both places, so they cannot drift for long:

1. `AuthService.registerPushToken` keeps calling Node `/v1.0/updateRegTokens` (unchanged), **and** writes `devices/{uid}/tokens/{sha256(token)}` `{token, platform, app, updatedAt}`. This one client write is allowed by rules for the owner only.
2. Token refresh: same method (already wired to `onTokenRefresh` in `main.dart`).
3. Logout: `_removePushToken` also deletes the Firestore token doc **before** `FirebaseAuth.signOut()`.
4. Cleanup: when FCM returns `registration-token-not-registered` / `invalid-argument`, `outboxSend` deletes that token doc. Docs not refreshed in 60 days are deleted by `dailyInventory`.
5. The local "already registered" check (`getFcmToken() == token`) moves to after both writes succeed, so a failed Firestore write retries on next launch.

The parent app (moving into this monorepo) needs the same exchange and token dual-write; until it moves, the change is made in its current repo.

### 7.3 Preferences

FRS 10.22 says "respect existing ERP notification preferences". Functions do not call Node (D7), so module preferences live in Firestore: users mute module notifications via `devices/{uid}.mute` per category.

---

## 8. Security Rules

### 8.1 Firestore

```
rules_version = '2';
service cloud.firestore {
  match /databases/{db}/documents {
    function signedIn() { return request.auth != null; }
    function inBranch(o, z, b) { return signedIn() && string(request.auth.token.orgId) == o
        && string(request.auth.token.zoneId) == z && string(request.auth.token.branchId) == b; }
    function access(o, z, b) { return get(/databases/$(db)/documents/orgs/$(o)/zones/$(z)/branches/$(b)/userAccess/$(request.auth.uid)).data; }
    function can(o, z, b, p) { return p in access(o, z, b).permissions; }
    function own() { return resource.data.personErpId == request.auth.token.personErpId
                         || resource.data.personErpId in request.auth.token.get('wardStudentIds', []); }

    match /orgs/{orgId}/zones/{zoneId}/branches/{branchId}/{coll}/{id} {
      allow write: if false;                    // Functions (Admin SDK) only
    }
    match /orgs/{orgId}/zones/{zoneId}/branches/{branchId}/inventoryItems/{id} {
      allow read: if inBranch(orgId, zoneId, branchId) && can(orgId, zoneId, branchId, 'inventory.items.view');
    }
    match /orgs/{orgId}/zones/{zoneId}/branches/{branchId}/inventoryBalances/{id} {
      allow read: if inBranch(orgId, zoneId, branchId) && can(orgId, zoneId, branchId, 'inventory.stock.view');
    }
    match /orgs/{orgId}/zones/{zoneId}/branches/{branchId}/libraryLoans/{id} {
      allow read: if inBranch(orgId, zoneId, branchId) && (own() || staff(orgId, zoneId, branchId));
    }
    match /devices/{uid}/tokens/{id} {
      allow read, write: if signedIn() && request.auth.uid == uid;
    }
    // ... one read rule per collection following the same pattern
  }
}
```

`auditLogs`, `requests`, `uniqueKeys`, `outbox`, `counters` have **no** client read or write.

### 8.2 Storage

Paths: `orgs/{orgId}/zones/{zoneId}/branches/{branchId}/{module}/{collection}/{docId}/{file}`. Rules: `orgId`/`zoneId`/`branchId` claim match, non-parent staff, max 10 MB, content types image/*, application/pdf, spreadsheet types. Uploads are only allowed to a path that `files.getUploadPath` has registered in a pending-upload doc; the owning callable then links the file to its record. Until that callable exists (first phase with uploads), Storage writes are denied.

Ceiling: file read access is per-module, not per-record. Per-record checks would need signed URLs from a Function; add if a record-level leak matters.

---

## 9. Import and export

**Import** (FRS 14)

1. Client downloads the template (static `.xlsx`/`.csv` per type, generated in Flutter from column definitions shared with the Function).
2. Upload to `<branch>/imports/{importId}/source.xlsx`.
3. `import.validate {importId, type, columnMap}`: parses (`exceljs` / `csv-parse`), applies the column map, validates each row (required fields, references, duplicates within file and against `uniqueKeys`), writes `imports/{id}/rows` with `ok|error|warning|duplicate` and returns the summary.
4. Client previews rows/errors (paginated).
5. `import.commit {importId, overwrite: false}`: enqueues `importWorker` tasks per 400 rows; each chunk is one transaction through the same code path as the single-record callable (so every rule above applies). `overwrite: true` requires `*.settings` permission.
6. `imports/{id}` keeps the final summary forever (import history).

Types: inventory categories, items, opening stock, stores, assets; library catalogue, copies, member mapping.

**Library books import** (client-side, `features/library`; replaces the generic flow above for the catalogue)

1. The page checks the whole sheet in the browser, then creates `libraryImports/{importId}` (file, library, `status: running`).
2. Each book is written by the client as a single add would be (`saveBook`, then `addCopies` per 200 copies), and every title, copy and `libraryBooks` record it creates carries `importId`. `firestore.rules` accepts `importId` only on create, in the caller's own running import (and its library); `importFinishedBy` is never written by a client.
3. The per-document triggers (`auditClientWrites` for catalogue, copies and books; the catalogue trigger also runs its search mirror) skip those writes (`isImportWrite`): no audit entry, no stats, no search update per document. Firestore still starts each trigger; it returns at once.
4. At the end the page calls `library.import.finish` (`functions/src/library/imports.ts`, up to 60 minutes). It reads the import's copies and titles, updates each touched title's `copyCount`, `availableCopies`, `holdings` and `libraryIds` and the `libraryStats/overall` figures in transactions of 200 titles (each title stamped `importFinishedBy`, which the triggers also skip and which makes a rerun skip titles already counted), writes the search mirror in bulk, writes one audit entry (`auditLogs/libraryImport_{importId}`, action `libraryBook.import`) and sets `status: done`.
5. An import whose page closed before the end stays `running`: the page lists the user's unfinished imports with a Finish button, and `dailyLibrary` finishes any left for 6 hours. Until then its books exist but are missing from search and the counts.

**Export**

- Lists on screen: CSV/XLSX generated client-side from the rows already loaded (current page or "all" up to 5000 rows).
- Reports: Flutter pages through the report query (same rules as the list), resolves person names via Node per page, and writes CSV/XLSX (`excel`) or PDF (`pdf`). A progress indicator keeps the UI responsive. Ceiling: very large exports (100k+ rows) are slow in the browser; move to a Function once names are not needed or Node is callable server-side.
- Labels: PDF generated in Flutter (`pdf` + `printing` packages) from the copy docs. Book copy labels are Code 128 on A4 sticker sheets (3 × 8 stickers of 50×25 mm, with cut lines); asset labels are 50×25 mm thermal roll labels, one per page.

---

## 10. Search, lists and dashboards

- **Pagination:** cursor-based (`startAfterDocument`), 25–50 rows per page.
- **Search:** Standard Firestore has no full-text search, so searchable collections are mirrored into the Enterprise database `search` (same paths, list-row fields only, `srcUpdatedAt` guards against out-of-order deliveries) by `onDocumentWritten` triggers (`syncItemSearch`, `syncBalanceSearch` (stock balances: item name; `syncBalanceItemNames` follows item renames; the client reads quantities from `(default)`), and, for Library, inside each collection's one `auditLibrary*` trigger (`mirrorWrites`: catalogue, loans, incidents, members, fines), so a write starts one function for audit, notices, stats and search). Clients query the mirror directly with the Firestore Pipelines `search` stage (`searchMirror` in `icue_firebase`: `documentMatches`, `where` filters, `sort`, `offset`/`limit`); `search.rules` lets a branch's staff read their own branch's mirror (inventory items need `inventory.items.view`) and nobody write. Exact lookups (code, ISBN, barcode, asset ID, RFID tag) stay equality queries on `(default)`.
  - **Web only.** The Flutter Pipelines SDK supports web alone, so `textSearchSupported` (`kIsWeb`) is false elsewhere; Inventory Items then match names in the client (items read once, up to a few thousand), and Store Stock, Library Catalogue, Issue Books, Members and Lost & Damaged hide their search boxes; those lists still filter by category, class and status.
  - Matching is whole-word, case-insensitive with stemming; **the engine has no prefix matching** (checked on a dev database, 2026-10-31; no wildcard, regex is refused in `search`), so the item, balance, catalogue and member mirrors add `prefixText`: every prefix of 3+ letters of each word, which makes half-typed words match. A mirror update is searchable in about 150 ms.
  - Needs a text index per project (`firebase/scripts/create-search-index.sh`; items: name, prefixText; balances: itemName, prefixText; catalogue: title, subtitle, authors, publisher, keywords). A catalogue query that is a valid ISBN is an exact lookup on `(default)` instead.
- **Dashboards:** Firestore aggregation queries (`count()`, `sum()`) with the same filters as the lists — e.g. low stock = `count()` where `isBelowReorderLevel == true`; stock value = `sum('value')`. No pre-computed counters.
  - **Library Overview** is the exception: counters in `libraryStats/overall` (branch figures, per library under `libraries`) and `libraryStats/day_yyyy-MM-dd` (that day's flows, same shape), kept only by the audit triggers (`library/stats.ts`) at write time, never by a scheduled job. Overdue is read from `dueOn` (active loans per due day); per-library titles and borrowers come from `holdings.{libraryId}` on the catalogue and `libraryIds` on the member, which the triggers keep. New copies are counted once by their acquisition record's trigger (`libraryBooks`: `quantity` copies, all `available`), not by each copy's, so adding 200 copies is one transaction on the title and the summary; the copies have no create trigger at all (`auditLibraryCopyUpdates`/`auditLibraryCopyDeletes`, `auditClientChanges`), so adding or importing copies starts no per-copy function. A title whose copies an unfinished import wrote cannot be deleted (`library.book.delete`), since those copies are not counted yet.
- **Popular/inactive books:** computed client-side over the selected period's loans. Ceiling: fine for tens of thousands of loans per period; add monthly stat docs if it gets slow.
- **Indexes:** `firebase/firestore.indexes.json`, one composite index per list filter/sort combination, added with each screen.

---

## 11. Scanning, RFID and offline

- One scan input in Flutter: camera (`mobile_scanner`) on mobile; USB/Bluetooth barcode scanners and RFID readers in keyboard-wedge mode on web/desktop (text field with autofocus + Enter). The scanned string is resolved by document ID (copy barcode) or equality on `assetId` or `rfidTag`.
- RFID: `rfidTag` fields on copies and assets; tag assignment screen. Fixed/gate readers that push events integrate later via an HTTP Function authenticated with a per-school key (FRS Phase 8). Not required for any basic operation.
- Offline:
  - Mobile: Firestore persistence on (default) → previously loaded records readable offline. Web: enable persistent cache.
  - All callables (issue, return, approvals) require a connection; the UI shows "needs connection" and nothing is queued.

---

## 12. Repository layout

```
firebase/
  firebase.json            # firestore, storage, functions (region asia-south1), emulators
  .firebaserc              # default: icueadmin-dev (alias dev); prod alias icueadmin
  firestore.rules
  firestore.indexes.json
  search.rules             # client read rules of the `search` database
  storage.rules
  functions/
    package.json, tsconfig.json
    src/
      index.ts             # exports
      shared/              # callable wrapper, auth/access, counters, uniqueKeys, audit, outbox, years
      inventory/           # one file per area: masters, stock, procurement, assets, jobs
      library/             # masters, copies, members, circulation, reservations, fines, transfers, jobs
      io/                  # import, export
    test/                  # vitest: pure business logic + emulator tests for transactions
  rules-tests/             # @firebase/rules-unit-testing against the emulator
features/
  inventory/lib/src/{models,services,providers,di}
  library/lib/src/{models,services,providers,di}   # Dart package `school_library` (`library` is reserved)
packages/icue_firebase/    # + auth, firestore, functions, storage; callable helper; paged query helper
features/auth/             # + Firebase custom-token exchange, token dual-write
apps/icueadmin/lib/features/{inventory,library}/   # UI
```

- Feature services call Firestore (reads) and callables (writes) through `icue_firebase`. They do not use `api_client`. AGENTS.md will be updated with this rule when the packages are created.
- Business logic that must not drift (fine calculation, due dates, unit conversion, FY derivation) lives in Functions and is unit-tested there. Dart models only parse and display.
- Melos: add `firebase/functions` scripts (`npm test`, `npm run build`), and the emulator suite to CI.

---

## 13. Resolved questions

| # | Answer | Effect |
| --- | --- | --- |
| Q1 | Node APIs only fetch users; Firestore stores ID references | D7, §4 (IDs only), §9 (client-side exports) |
| Q2 | Node provides roles and departments per school | Permission editor lists Node roles |
| Q3 | Parent app uses the `icueadmin` project, is ours, will move into this monorepo; parents view only | D9, §3.1, §7.2 |
| Q4 | Firestore database to be created by the owner: **Standard edition, Native mode, `asia-south1`**, project on Blaze plan | Prerequisite for Phase 0 |
| Q5 | Students never sign in; access only via parents | No `student` person type |

Still needed before the related screens: the exact Node endpoints (request/response) for students by class/section, staff, departments, roles and academic years.

## 14. Environments

| | Dev | Prod |
| --- | --- | --- |
| Firebase project | `icueadmin-dev` (same settings: Standard, Native, `asia-south1`, Blaze) | `icueadmin` |
| Node backend | Existing dev Node | Existing prod Node |
| `firebaseToken` signing account | Service account of `icueadmin-dev` | Service account of `icueadmin` |
| App IDs | Separate dev Android/iOS app IDs (flavor), installs side by side with prod | Current IDs |

- `firebase/.firebaserc` defines aliases `dev` and `prod`; the default is `dev`. Production deploys must name `--project prod` explicitly.
- The Flutter app selects Firebase options and the API environment from the same `ENV` dart-define. Dev gets its own `firebase_options` and per-flavor `google-services.json` / `GoogleService-Info.plist`.
- Rules, indexes and Functions deploy to dev first. Rules tests and function tests run on the emulator and need no project.
- The `search` database (Enterprise, Native, `asia-south1`, ID `search`) is created by the owner in each project, followed by `scripts/create-search-index.sh <project>`.
- Seed data (default categories, units, `rolePermissions`) is created per project by a script; production data is never copied to dev.
- The Node `ENV` and the app's Firebase project must match, or the custom token is rejected.

## 15. Build order

Inventory first (it drives most shared pieces), Library second, following FRS §28/§29 phases. Phase 0 is shared and done once:

| Phase | Deliverable |
| --- | --- |
| 0 | `firebase/` scaffold, emulators, Node `firebaseToken` endpoint, Flutter exchange, `session.sync`, `userAccess`, permission map, callable wrapper (idempotency, audit, counters, uniqueKeys), token dual-write, outbox sender, rules test harness |
| Inv 1–8 | Per FRS §28 |
| Lib 1–8 | Per FRS §29 (reuses Phase 0 and the import/export patterns from Inventory) |

Each phase ships: Functions + rules + rules tests + Function unit tests + Dart models/services + icueadmin screens.
