# مدرسة عمر بن الخطاب: Architecture

Offline-first Flutter app (Android + iOS) for managing a Quran school for women and girls.
First user: معلمة إكرام. Roles (teacher / admin) exist in the model so more accounts can be added later.

## 1. Principles
1. **Offline only.** Every feature works without a network; the app makes no network call at all.
2. **The database enforces the rules** (constraints and triggers), so a UI bug cannot corrupt data.
3. **History is sacred.** Students are archived, never deleted; payments and Quran records are voided, never overwritten or removed; group membership is dated.
4. **Attendance and payment are independent.** No key, trigger or query links them; payment status derives from payments only.
5. **Everything on screen comes from the database.** No hard-coded figures, no fake data.

## 2. Layers
```
lib/
  main.dart                  applies a pending restore, opens the encrypted DB, starts the app (or a safe error screen)
  app/                       MaterialApp (ar, RTL), Riverpod providers (repositories + live query streams)
  core/
    theme, widgets/          design system: AppCard, StatTile, Pill, SelectField, DateField, BarsChart, Islamic pattern ...
    l10n/                    Arabic strings, Arabic dates and amounts
    security/                PinHasher (PBKDF2), SecureKeyStore (Keychain / Keystore)
    services/                PdfExporter, ExcelExporter, ExportService, BackupService, ScreenSecurity
    errors/, utils/          Arabic error mapping, digits, dates, search, month series
  domain/                    enums, validators, permissions, schedule generator, calendar math, report model, Quran lookups
  data/
    database/                Drift tables, AppDatabase, encrypted connection, seeds, triggers (generated)
    sql/queries.dart         EVERY SQL statement of the app
    repositories/            students, groups, sessions, attendance reports, progress, payments, reports, dashboard
    models.dart              row models (pure Dart)
  features/                  auth, shell, dashboard, students, groups, sessions, attendance, progress, quran,
                             payments, reports, settings, more
test/  tool/  docs/
```
State: **Riverpod** (`StreamProvider` per list, so every screen updates by itself after any write).
UI never contains SQL; repositories are the only code that talks to Drift.

## 3. Data model (20 tables)
The 18 tables of the specification plus `progress_levels` (customisable levels) and `group_schedules` (weekly rules).
Spec item 1 (blank in the brief) is `teachers`; `groups` is `learning_groups` (reserved word in SQLite).

| Area | Tables |
|---|---|
| Accounts | `teachers` |
| People | `students`, `learning_groups`, `group_memberships`, `group_schedules` |
| Sessions | `sessions`, `session_students` (roster), `attendance` |
| Quran | `quran_surahs` (114), `quran_ayahs` (6236), `quran_juz` (30), `quran_juz_ayahs` |
| Progress | `memorization_records`, `revision_records`, `progress_levels` |
| Money | `subscription_periods` (monthly bill), `payments` (receipts) |
| Infrastructure | `notifications`, `sync_queue` (unused in v1), `app_settings` |

| Rule | Enforced by |
|---|---|
| One attendance per student per session; only for rostered students | `UNIQUE` + composite FK |
| Session completes only when everyone has attendance | trigger |
| Quran records reference a valid surah AND ayah | composite FKs to `quran_ayahs` |
| Progress is append-only (void + re-enter) | `append_only` triggers, `voided_at` |
| No hard delete of students / payments / attendance / progress / memberships | `no_delete` triggers |
| One open group per student; history kept | partial unique index + dated rows |
| No over-payment, no duplicate payment | trigger + unique `idempotency_key` + unique `(student, month)` |
| Payment status never derives from attendance | triggers read `payments` only (tested) |
| Only a teacher confirms / voids a payment | `confirmed_by NOT NULL` + `Permissions` |
| `updated_at` always right | trigger |

Conventions: money = integer DZD; calendar dates = `'YYYY-MM-DD'` text, months `'YYYY-MM'`; session times = minutes since midnight (school time, Africa/Algiers); instants = UTC unix seconds; weeks start Saturday. A memorization record covers one surah (a recitation crossing surahs = two records). A student's current position = end of her latest non-voided record.

## 4. Security
| Threat | Mitigation |
|---|---|
| Phone lost, file extracted | DB encrypted (SQLite3MultipleCiphers), random 256-bit key in Keychain / Keystore; refuses to start if the cipher is missing |
| Someone picks up the unlocked phone | PIN (4-6 digits, weak ones rejected), PBKDF2-HMAC-SHA256 100k, lock-out 30 s doubling per 5 failures, auto-lock after 60 s in background |
| Cloud backup leak | `allowBackup=false` (docs/PLATFORM_SETUP.md); DB in the app-support folder |
| Screenshots / app-switcher preview | Android `FLAG_SECURE` and iOS blur (native snippets in PLATFORM_SETUP.md; no-op if missing) |
| Exports lying around | exports are temp files, purged after a day |
| Phone replaced / lost | encrypted backup with a passphrase (`VACUUM INTO` + rekey); restore is staged and applied at next start |

Limits: a short PIN has little entropy (its strength is the lock-out + device-bound key). There is no PIN recovery and no biometrics (deliberately out of scope). A lost device key (phone reset) makes the DB unreadable: restore from backup. Weekly backups are the teacher's responsibility.

## 5. Exports
One `Report` model (title + sections of tables) feeds one PDF renderer and one Excel renderer, so all 8 reports behave the same.
PDF: Amiri font (the `pdf` package shapes Arabic via presentation forms; Tajawal lacks many of them, so it is not used in PDFs), columns reversed because `pw.Table` is always left-to-right. Excel: right-to-left sheet, styled header, numeric cells.

## 6. Quran data
Seeded at first run from `tool/quran_data.py`: names, ayah counts, numbering, juz boundaries (validated: 114 / 6236 / 30; juz 1 = 148 ayahs, juz 30 = 564). No Quranic text or mushaf page numbers are bundled; `quran_ayahs.text_uthmani` / `page` are nullable and can be filled later from a verified source (check its licence). Progress tracking does not need them.

## 7. Verification status (what was and was not proven)
| Check | Result |
|---|---|
| Integrity rules on real SQLite (`verify_schema.py`) | 41 / 41 |
| All 71 app SQL statements + flows on real SQLite (`verify_queries.py`) | 83 / 83 |
| Quran data validation | 114 surahs, 6236 ayahs, 30 juz |
| Flutter-free Dart modules: real analyzer + 54 assertions | pass |
| Data layer type-checked against a Drift API stub | pass |
| Parse of all 98 Dart files | pass |
| `pdf` and `excel` APIs | read from the packages' sources; not executed |
| **Flutter UI, Drift code generation, `flutter test`, PDF/Excel output, backup/restore, Android/iOS runs** | **NOT run: no Flutter SDK in the build environment.** Expect a few compile fixes on first `flutter run`; follow docs/TEST_PLAN.md |

## 8. Out of scope / next
Optional cloud sync (`sync_queue`), notifications UI, biometrics / PIN recovery, Quran text and page import, iPad layout.
