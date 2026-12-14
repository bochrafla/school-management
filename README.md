# مدرسة عمر بن الخطاب: Quran School Management

Offline-first Flutter app (Android + iOS), Arabic / RTL, for a Quran school for women and girls.
All data stays encrypted on the device; the app never uses the network. See `docs/ARCHITECTURE.md`.

## Set up

```bash
flutter create --platforms=android,ios --org dz.omarquran --project-name omar_quran_school .
# apply docs/PLATFORM_SETUP.md (Android minSdk/backup/screen-security, iOS snippet)
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # generates app_database.g.dart
flutter test
flutter run
```
`flutter create .` keeps our `lib/`, `pubspec.yaml`, `test/`. If it overwrites `lib/main.dart` or adds
`test/widget_test.dart`, restore ours / delete that file.

If `pub get` complains about the SDK, update Flutter (the encrypted-SQLite build hook and recent `pdf`
need a current SDK). Do not remove the `hooks:` block in `pubspec.yaml`: without it the app refuses to start
(by design: it never silently falls back to an unencrypted database).

## What is in the app

| Phase | Features |
|---|---|
| 1 | Islamic design system, encrypted database (20 tables), first-run teacher name + PIN, PIN lock with lock-out, auto-lock after 60 s |
| 2 | Students (add / edit / search / filter / archive, automatic codes OK-W-0001 and OK-C-0001), groups, moves with dated history |
| 3 | Sessions: day / week / month calendar, weekly recurring schedules, fast attendance workflow, separate women / children absence reports |
| 4 | Memorization + revision: surah / ayah / juz, evaluation levels (customisable), multi-student fast entry, append-only history with voiding, juz coverage |
| 5 | Monthly subscriptions (500 DZD / 4 sessions), partial payments, receipts (PDF), void with history |
| 6 | Dashboard with live figures, upcoming sessions, recent activity and charts; 8 reports as PDF and Excel |
| 7 | Encrypted backup / restore, screenshot protection, startup-error screen, test plan, deployment guide |

Authentication is intentionally minimal (one PIN lock). There is no PIN recovery and no biometrics: if the PIN is forgotten, restore from a backup on a fresh install.

## Before you use it with real data
1. Run the automated checks (below), then the manual checklist in `docs/TEST_PLAN.md` on one Android and one iPhone.
2. Put the real logo in `assets/images/logo.png` (the current file is a placeholder).
3. Quran *text* and mushaf page numbers are not bundled (structure, ayah numbering and juz are). Progress tracking does not need them.

## Automated checks

```bash
flutter test                         # Dart tests on the real Drift schema
python3 tool/verify_schema.py        # 41 integrity-rule checks on real SQLite
python3 tool/verify_queries.py       # every SQL statement of the app (71) + 83 flow checks
sh tool/check_pure.sh                # type-check + 54 assertions for the Flutter-free modules  (needs `dart`)
sh tool/check_repos.sh               # type-check the data layer against a Drift API stub        (needs `dart`)
sh tool/check_syntax.sh              # parse every Dart file                                      (needs `dart`)
```
Generators: `tool/gen_quran_seed.py` (validated Quran structure) and `tool/gen_schema_extras.py` (triggers).
