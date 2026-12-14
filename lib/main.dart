import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/providers.dart';
import 'core/l10n/strings.dart';
import 'core/security/secure_key_store.dart';
import 'core/services/backup_service.dart';
import 'core/services/export_service.dart';
import 'core/services/screen_security.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'data/database/app_database.dart';
import 'data/database/connection.dart';
import 'data/repositories/settings_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);

  // Offline-first: everything below is local. No network call is made anywhere in the app.
  try {
    await BackupService.applyPendingRestore(); // must happen BEFORE the database is opened
    unawaited(ExportService.purgeOldExports()); // exports hold personal data: never keep them for long

    final key = await SecureKeyStore().getOrCreateDatabaseKey();
    final db = AppDatabase(openEncryptedExecutor(key));
    final secure = (await SettingsRepository(db).get('screen_secure')) != '0'; // also opens + migrates the DB
    await ScreenSecurity.setEnabled(secure);

    runApp(ProviderScope(overrides: [databaseProvider.overrideWithValue(db)], child: const SchoolApp()));
  } catch (e) {
    runApp(const _StartupError());
  }
}

/// Shown instead of crashing if the encrypted database cannot be opened (e.g. the device key was lost
/// after a phone reset). The data file is never deleted automatically.
class _StartupError extends StatelessWidget {
  const _StartupError();

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [],
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Center(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.lock_reset_rounded, size: 56, color: AppColors.danger),
                  SizedBox(height: 16),
                  Text(S.appName, style: AppText.pageTitle),
                  SizedBox(height: 12),
                  Text(
                    'تعذّر فتح قاعدة البيانات المشفّرة على هذا الجهاز.\n\n'
                    'إن كنتِ قد غيّرتِ الهاتف أو أعدتِ ضبطه فمفتاح التشفير لم يعد موجوداً. '
                    'أعيدي تثبيت التطبيق ثم استعيدي آخر نسخة احتياطية من الإعدادات.\n\n'
                    'لم يُحذف أي ملف.',
                    textAlign: TextAlign.center,
                    style: TextStyle(height: 1.8),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );
}
