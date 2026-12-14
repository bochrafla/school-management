# Deployment

## Versioning and data safety
- `pubspec.yaml` `version: x.y.z+build`. Increase `+build` for every store upload.
- The database schema is versioned (`AppDatabase.schemaVersion`). To change a table: edit `tables.dart` AND
  `tool/schema_reference.sql`, bump `schemaVersion`, write the step in `onUpgrade`, add a test, run
  `python3 tool/verify_schema.py && python3 tool/verify_queries.py && flutter test`. Never ship a schema change
  without a migration: the teacher's data lives only on her phone.
- Tell the teacher to make a backup (Settings) before every app update and weekly otherwise.

## Android
1. Create a keystore once and keep it (and its password) safe: `keytool -genkey -v -keystore ~/omar-school.jks -keyalg RSA -keysize 2048 -validity 10000 -alias omar`.
2. `android/key.properties` (never commit):
   ```
   storePassword=...   keyPassword=...   keyAlias=omar   storeFile=/home/you/omar-school.jks
   ```
3. Wire it in `android/app/build.gradle(.kts)` (`signingConfigs.release`), then
   `flutter build appbundle --release` and upload `build/app/outputs/bundle/release/app-release.aab`.
4. Apply docs/PLATFORM_SETUP.md first (allowBackup=false, minSdk 23, screen-security handler).
5. For direct distribution: `flutter build apk --release --split-per-abi`.

## iOS
1. Open `ios/Runner.xcworkspace` in Xcode, set the team / bundle id, deployment target 13+.
2. `flutter build ipa --release`, then upload with Transporter / Xcode Organizer. Apply the AppDelegate snippet first.

## Launcher icon
Add to `pubspec.yaml`:
```yaml
dev_dependencies:
  flutter_launcher_icons: ^0.14.0
flutter_launcher_icons:
  android: true
  ios: true
  image_path: assets/images/logo.png
```
then `dart run flutter_launcher_icons`.

## Store / privacy notes
- The app collects nothing, has no accounts server and makes no network calls; say so in the privacy policy.
- It stores personal data of women and children (names, phones, attendance) only on the device, encrypted.
