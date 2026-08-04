# Invoice SMS Manager

A production-ready Flutter app for daily automated invoice SMS management —
select clients, enter today's amount, send templated SMS invoices in bulk,
track delivery status in real time, retry failures individually, and keep
a full searchable history with JSON/CSV backup & restore.

Built with **Riverpod** (state management) + **sqflite** (local persistence)
+ the **`telephony`** plugin (native Android SMS sending via `SmsManager`).

---

## 1. Setup

### Prerequisites
- Flutter SDK (stable channel, 3.22+ recommended — uses `Color.withValues`,
  a 3.27+ API; on older stable channels swap those four call sites for
  `.withOpacity()`)
- Android SDK, minSdk 23+ (required by the `telephony` plugin)
- A physical Android device or emulator with an active SIM (SMS sending is
  not supported on most emulators without a configured modem — test on a
  real device for the send flow)

### Steps
```bash
# 1. Install dependencies
flutter pub get

# 2. Set up Android local config
cp android/local.properties.example android/local.properties
# then edit android/local.properties with your actual SDK paths

# 3. Generate launcher icons & gradle wrapper (not included — see note below)
flutter create . --platforms=android

# 4. Run
flutter run
```

**Note on `flutter create .`:** this project was hand-authored file-by-file
rather than scaffolded, so a few purely-generated artifacts are
intentionally omitted and should be regenerated locally:
- `android/gradlew` / `gradlew.bat` / `gradle/wrapper/` (gradle wrapper jar)
- `android/app/src/main/res/mipmap-*/ic_launcher.png` (default launcher icon)
- `ios/` folder, if you also need iOS (this spec was Android-first given
  `SEND_SMS` has no iOS equivalent — Apple does not permit silent
  background SMS sending on iOS at all, by design)

Running `flutter create . --platforms=android` in the project root fills
in exactly those generated pieces without touching any of the hand-written
source above — it's additive/idempotent for files that already exist.

---

## 2. Architecture

```
lib/
├── main.dart                     # Entry point, theme, ProviderScope
├── models/                       # Plain data classes (no logic beyond mapping)
│   ├── client.dart
│   ├── invoice_log.dart          # + InvoiceStatus enum (pending/sent/failed)
│   └── send_queue_item.dart      # Transient UI state: selection + amount + live status
├── services/
│   ├── db_helper.dart            # Raw sqflite connection, schema, migrations
│   ├── sms_service.dart          # Permissions, validation, native SMS send
│   └── backup_service.dart       # JSON/CSV export, restore, share sheet
├── repositories/                 # Typed CRUD on top of db_helper — the only
│   ├── client_repository.dart    #   layer that touches raw SQL
│   └── invoice_log_repository.dart
├── providers/                    # Riverpod state — the "controller" layer
│   ├── core_providers.dart       # DI: repository/service singletons
│   ├── client_provider.dart      # Client list + search filter
│   ├── send_queue_provider.dart  # Home screen selection/amount state
│   ├── send_orchestrator_provider.dart  # Batch send + progress + retry
│   └── history_provider.dart     # History screen filter state
├── screens/                      # One folder per screen, UI only
│   ├── home/home_screen.dart
│   ├── send_status/send_status_screen.dart
│   ├── history/history_screen.dart
│   ├── clients/client_management_screen.dart
│   └── settings/settings_screen.dart
├── widgets/                      # Shared, reusable UI pieces
│   ├── client_selection_tile.dart
│   ├── status_badge.dart
│   └── summary_card.dart
├── theme/app_theme.dart
└── utils/
    ├── formatters.dart           # Currency/date display formatting
    └── validators.dart           # Form-field validation strings
```

**Separation of concerns**, top to bottom:
`Screens` (dumb UI, `ConsumerWidget`) → `Providers` (business logic,
Riverpod `Notifier`s) → `Repositories` (typed persistence) → `Services`
(db_helper/sqflite, telephony/permission_handler, file/share plugins).
Nothing above the repository layer touches SQL, and nothing above the
service layer touches a plugin API directly — so swapping `sqflite` for
`isar`, or `telephony` for a custom `MethodChannel`, only touches one file
each.

### Why one `Notifier` drives both Home and Send Status
`SendQueueNotifier` (in `send_queue_provider.dart`) holds one list of
`SendQueueItem` — client + selection + amount + **live send status**. The
Home screen reads/writes selection and amount; the Send Status screen
reads/writes `sendStatus`. Same source of truth means "Resend" on a failed
item calls the *exact* same `_sendSingle()` path as the original batch
send — no duplicated logic, no drift between the two flows.

### Why sends are sequential, not parallel
`SendOrchestratorNotifier.sendBatch()` awaits each SMS one at a time with
a short pacing delay between sends. Android's `SmsManager` and several
carriers throttle or silently drop rapid-fire native sends from a single
app — sequential sending with pacing is what reliably gets invoices
delivered in practice, at the cost of total batch time (roughly `0.4s ×
client count` plus actual send latency). If your volume is high enough
that this matters, the natural next step is a background `WorkManager`
task rather than parallelizing sends further.

---

## 3. Database Schema

```sql
CREATE TABLE clients (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  phone_number TEXT NOT NULL,
  created_at TEXT NOT NULL
);

CREATE TABLE invoice_log (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  client_id INTEGER NOT NULL,
  client_name TEXT NOT NULL,      -- denormalized: history survives client deletion*
  phone_number TEXT NOT NULL,     -- denormalized: same reason
  amount REAL NOT NULL,
  date TEXT NOT NULL,
  status TEXT NOT NULL,           -- 'pending' | 'sent' | 'failed'
  sent_at TEXT,
  failure_reason TEXT,
  FOREIGN KEY (client_id) REFERENCES clients (id) ON DELETE CASCADE
);
```
*Note: `ON DELETE CASCADE` means deleting a client **does** delete their
invoice history at the DB level (per the spec's client-management
requirement). `client_name`/`phone_number` are still denormalized onto
each log row so historical display logic never needs a join — this is a
read-optimization for the History screen's filter queries, not a
data-integrity mechanism.

Indexes on `invoice_log.date`, `invoice_log.client_id`, and
`clients.name` keep the History screen's filters and the Home screen's
search fast even with a large history table, since filtering happens in
SQL rather than in Dart.

---

## 4. Permissions & Edge Cases

- **Contextual permission requests**: `SEND_SMS`/`READ_PHONE_STATE` are
  requested the first time the user taps "Send Invoices," not on app
  launch — this measurably improves grant rates versus a cold-start
  prompt the user has no context for yet.
- **Permanently-denied handling**: if the user has denied SMS permission
  with "Don't ask again," the app detects this and deep-links to app
  settings instead of re-prompting (which Android would silently ignore).
- **Phone validation**: `SmsService.isValidPhoneNumber` strips
  spaces/dashes/parens and requires 7–15 digits with an optional leading
  `+`, applied both at Add/Edit Client form-level (friendly inline error)
  and again immediately before every send (hard stop — never hands a
  malformed number to the platform channel).
- **Dual-SIM**: the `telephony` plugin's `sendSms` uses the device's
  configured **default SIM** automatically unless a specific subscription
  ID is passed — satisfying "send via default SIM" with no extra UI.
- **Send-result reporting**: dispatch outcome (queued vs. rejected) is
  what's surfaced as "Sent"/"Failed," not a delayed carrier delivery
  receipt — delivery receipts need a separate broadcast receiver and are
  unreliable across OEMs/carriers, so this matches how most invoicing/bulk
  SMS apps report status in practice. A 20-second timeout on the native
  callback treats "no confirmation either way" as an optimistic success
  (message left the outbox); tighten this to a failure in
  `sms_service.dart` if your compliance needs stricter proof of delivery.
- **Empty/invalid input**: the "Send Invoices" button is disabled until at
  least one client is both selected *and* has a valid positive amount
  typed in — enforced via `SendQueueItem.isReadyToSend`.

---

## 5. Key Files for Customization

| Want to change...                          | Edit this file |
|---------------------------------------------|-----------------|
| The SMS message template                    | `services/sms_service.dart` → `buildInvoiceMessage()` |
| Colors / branding                           | `theme/app_theme.dart` |
| Send pacing delay / retry behavior          | `providers/send_orchestrator_provider.dart` |
| Phone number validation rules               | `services/sms_service.dart` + `utils/validators.dart` |
| Backup file format / fields                 | `services/backup_service.dart` |
| Database schema / add a column              | `services/db_helper.dart` (bump `_dbVersion`, add an `onUpgrade` migration) |

---

## 6. Known Limitations / Next Steps

- No automated tests included in this deliverable — recommend adding
  `mocktail`-based repository/service unit tests plus a widget test for
  the Home screen's send-button enablement logic before shipping.
- No iOS target: Apple does not allow apps to send SMS programmatically
  in the background at all (by OS-level design, not a limitation of this
  codebase) — an iOS build of this app would need to fall back to
  composing a message in the native SMS app for the user to manually
  tap-send, which is a materially different UX than what's spec'd here.
- Backup/restore currently replaces all local data wholesale; a
  merge-instead-of-replace restore mode would be a reasonable v2 addition
  if multi-device sync becomes a requirement.
