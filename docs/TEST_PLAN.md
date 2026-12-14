# Device test plan (Android + iOS)

Automated checks cannot replace these: run them on at least one Android phone and one iPhone before using the
app with real data. Tick each line on each platform. Use **airplane mode** for the whole run.

## 0. Preparation
- [ ] `flutter pub get`, `dart run build_runner build --delete-conflicting-outputs`, `flutter test` all pass.
- [ ] Release build installs: `flutter build apk --release` / `flutter build ios --release`.
- [ ] Airplane mode ON. Nothing in the app asks for the internet.

## 1. First run, security (Phase 1 / 7)
- [ ] First launch asks for the teacher name + PIN; weak PINs (0000, 1234) are refused.
- [ ] Wrong PIN 5 times locks for 30 s; correct PIN afterwards works.
- [ ] Putting the app in the background for > 60 s asks for the PIN again.
- [ ] Android: screenshots are blocked (black/blocked) while "منع لقطات الشاشة" is on; allowed when off. (needs MainActivity snippet)
- [ ] iOS: app-switcher preview is blurred (needs AppDelegate snippet).
- [ ] The whole UI is right-to-left; Arabic text is joined correctly; digits are Latin.

## 2. Students and groups (Phase 2)
- [ ] Add a woman (code OK-W-0001) and a girl (OK-C-0001; mother's phone required, 18+ rejected).
- [ ] Search by name, code, phone (also typing Arabic-Indic digits); filters by category, status, group.
- [ ] Create two groups, move a student A to B to A: history shows 3 rows, only one open.
- [ ] Archive a student: she leaves her group, stays in "المؤرشفات", her records are intact; restore works.

## 3. Sessions and attendance (Phase 3)
- [ ] Add a weekly rule (Friday 08:00 to 12:00): sessions appear in day / week / month views (week starts Saturday).
- [ ] Open a session: "الجميع حاضرات", then change one student to absent with a reason, one to excused.
- [ ] Finishing the session is refused until every student is marked; allowed afterwards.
- [ ] Absence report: women and children shown separately; filter by month, group, justified / unjustified; "by session" lists the absent women of that session; a student with 3+ absences is flagged.
- [ ] Marking an absence does NOT change that student's payment status.

## 4. Quran memorization and revision (Phase 4)
- [ ] Record memorization 2:141 to 143 (juz 1 to 2); pre-filled start = student's next ayah.
- [ ] 1:8 and "end before start" are refused with a clear Arabic message.
- [ ] "حفظ والتالية" jumps to the next present student without records; the indicator turns green.
- [ ] Void a record: it is greyed out in the history and no longer counted; nothing is deleted.
- [ ] Student page: juz grid, monthly charts, last position are correct. Custom level added in Settings appears in the pickers.

## 5. Payments (Phase 5)
- [ ] The month's bills appear for active students (500 DZD, 4 sessions).
- [ ] Pay 300 -> "جزئي"; pay 200 -> "مدفوع"; paying more is refused; a second tap on "تأكيد" does not create a second payment.
- [ ] Receipt PDF opens and shares; Arabic is joined and the amounts are right.
- [ ] Void a payment: the balance re-opens; the voided row stays visible.

## 6. Reports and exports (Phase 6)
- [ ] All 8 reports export as PDF and Excel; open the PDFs: Arabic joined, columns right-to-left, page numbers, logo.
- [ ] Open the Excel files in Excel and Google Sheets: sheet is right-to-left, header row coloured, numbers are numeric.
- [ ] Dashboard figures match the lists (students, today's sessions, income, absences); charts show the last 6 months.

## 7. Backup and restore (Phase 7)
- [ ] Create a backup with a passphrase; share it to Files / e-mail.
- [ ] Restore it on a second phone (fresh install, create a teacher): data appears after restarting the app.
- [ ] Wrong passphrase / a random file are refused with a clear message; the existing data is untouched.
- [ ] Restoring over existing data keeps `omar_school.db.before_restore` as a safety copy.

## 8. Robustness
- [ ] Kill the app during a payment / attendance save: no half-saved rows after restart.
- [ ] Uninstall + reinstall on Android: the app starts empty (no backup was taken by the OS); restore from your backup file.
- [ ] 300 students, 100 sessions: lists stay smooth.
