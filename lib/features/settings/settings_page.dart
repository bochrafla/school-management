import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/errors/app_exception.dart';
import '../../core/l10n/arabic_format.dart';
import '../../core/l10n/strings.dart';
import '../../core/services/backup_service.dart';
import '../../core/services/screen_security.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/digits.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/section_title.dart';
import '../../core/widgets/ui_helpers.dart';
import '../auth/auth_controller.dart';
import 'levels_page.dart';

final _feeProvider = FutureProvider.autoDispose<int>((ref) => ref.watch(settingsRepositoryProvider).getInt('subscription_fee_dzd', fallback: 500));
final _sessionsProvider = FutureProvider.autoDispose<int>((ref) => ref.watch(settingsRepositoryProvider).getInt('sessions_per_subscription', fallback: 4));
final _secureScreenProvider = FutureProvider.autoDispose<bool>((ref) async => (await ref.watch(settingsRepositoryProvider).get('screen_secure')) != '0');

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider).value;
    final teacher = auth is AuthUnlocked ? auth.teacher : null;
    final fee = ref.watch(_feeProvider).value;
    final sessions = ref.watch(_sessionsProvider).value;
    final secure = ref.watch(_secureScreenProvider).value ?? true;

    Widget tile(IconData icon, String title, {String? subtitle, VoidCallback? onTap, Widget? trailing}) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: AppCard(
            onTap: onTap,
            child: Row(children: [
              Icon(icon, color: AppColors.emerald),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w700)), if (subtitle != null) Text(subtitle, style: AppText.statLabel)])),
              trailing ?? (onTap == null ? const SizedBox.shrink() : const Icon(Icons.chevron_left_rounded, color: AppColors.muted)),
            ]),
          ),
        );

    return Scaffold(
      appBar: appBar(S.navSettings),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
        const SectionTitle(S.teacherProfile),
        AppCard(
          child: Row(children: [
            const CircleAvatar(radius: 26, backgroundColor: AppColors.beige, child: Icon(Icons.person_rounded, color: AppColors.emerald, size: 30)),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(teacher?.fullName ?? '', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)), Text(teacher?.role.label ?? '', style: const TextStyle(color: AppColors.muted))])),
            IconButton(tooltip: S.editName, icon: const Icon(Icons.edit_rounded, color: AppColors.emerald), onPressed: teacher == null ? null : () => _editName(context, ref, teacher.fullName)),
          ]),
        ),
        const SizedBox(height: 10),
        tile(Icons.lock_rounded, S.lockNow, onTap: () => ref.read(authControllerProvider.notifier).lock()),

        const SectionTitle('الاشتراكات'),
        tile(Icons.payments_rounded, 'قيمة الاشتراك الشهري', subtitle: fee == null ? '…' : ArabicFormat.dzd(fee), onTap: () => _editNumber(context, ref, title: 'قيمة الاشتراك الشهري (دج)', key: 'subscription_fee_dzd', current: fee ?? 500, min: 0, provider: _feeProvider)),
        tile(Icons.event_repeat_rounded, 'عدد الحصص التي يغطيها الاشتراك', subtitle: sessions == null ? '…' : '$sessions حصص', onTap: () => _editNumber(context, ref, title: 'عدد الحصص في الاشتراك', key: 'sessions_per_subscription', current: sessions ?? 4, min: 1, provider: _sessionsProvider)),
        const Text('التغيير يسري على الأشهر التي تُنشأ بعد الآن؛ الأشهر السابقة تحتفظ بقيمتها.', style: AppText.statLabel),

        const SectionTitle('الحفظ والمراجعة'),
        tile(Icons.stacked_bar_chart_rounded, 'مستويات الحفظ والمراجعة', subtitle: 'إضافة مستويات خاصة أو تعديل الأسماء', onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const LevelsPage()))),

        const SectionTitle('النسخ الاحتياطي'),
        tile(Icons.backup_rounded, 'إنشاء نسخة احتياطية مشفّرة', subtitle: 'ملف واحد محمي بكلمة سر تختارينها', onTap: () => _backup(context, ref)),
        tile(Icons.restore_rounded, 'استعادة نسخة احتياطية', subtitle: 'تستبدل كل البيانات الحالية', onTap: () => _restore(context, ref)),

        const SectionTitle('الخصوصية'),
        tile(Icons.screenshot_monitor_rounded, 'منع لقطات الشاشة', subtitle: 'يحجب المحتوى في لقطات الشاشة ومعاينة التطبيقات الأخيرة', trailing: Switch(value: secure, onChanged: (v) async {
          await ref.read(settingsRepositoryProvider).set('screen_secure', v ? '1' : '0');
          await ScreenSecurity.setEnabled(v);
          ref.invalidate(_secureScreenProvider);
        })),
        const AppCard(child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(Icons.shield_rounded, color: AppColors.goldDeep), SizedBox(width: 12), Expanded(child: Text(S.dataStaysOnDevice, style: TextStyle(height: 1.6, color: AppColors.muted)))])),
      ]),
    );
  }

  Future<void> _editName(BuildContext context, WidgetRef ref, String current) async {
    final controller = TextEditingController(text: current);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(S.editName),
        content: TextField(controller: controller, autofocus: true, textInputAction: TextInputAction.done),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text(S.cancel)),
          FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(96, 44)), onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text(S.save)),
        ],
      ),
    );
    controller.dispose();
    if (result == null || result.isEmpty || result == current) return;
    await ref.read(authControllerProvider.notifier).rename(result);
    if (context.mounted) showMessage(context, S.nameSaved);
  }

  Future<void> _editNumber(BuildContext context, WidgetRef ref, {required String title, required String key, required int current, required int min, required FutureProvider<int> provider}) async {
    final c = TextEditingController(text: '$current');
    final value = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, autofocus: true, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩]'))], decoration: AppTheme.input('القيمة')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text(S.cancel)),
          FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(96, 44)), onPressed: () => Navigator.pop(ctx, int.tryParse(Digits.toLatin(c.text.trim()))), child: const Text(S.save)),
        ],
      ),
    );
    c.dispose();
    if (value == null || !context.mounted) return;
    if (value < min) {
      showMessage(context, 'القيمة يجب ألا تقل عن $min', error: true);
      return;
    }
    await ref.read(settingsRepositoryProvider).set(key, '$value');
    ref.invalidate(provider);
  }

  /// Asks for a backup passphrase (twice when creating).
  Future<String?> _askPassphrase(BuildContext context, {required bool confirmTwice, required String title}) async {
    final a = TextEditingController(), b = TextEditingController();
    String? error;
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(title),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            if (confirmTwice) const Padding(padding: EdgeInsets.only(bottom: 10), child: Text('احفظي كلمة السر جيداً: لا يمكن استعادة النسخة بدونها ولا يمكن استرجاعها إن نُسيت.', style: TextStyle(height: 1.6, color: AppColors.danger))),
            TextField(controller: a, obscureText: true, autofocus: true, decoration: AppTheme.input('كلمة السر (8 أحرف على الأقل)')),
            if (confirmTwice) ...[const SizedBox(height: 10), TextField(controller: b, obscureText: true, decoration: AppTheme.input('تأكيد كلمة السر'))],
            if (error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(error!, style: const TextStyle(color: AppColors.danger))),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text(S.cancel)),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
              onPressed: () {
                if (a.text.length < BackupService.minPassphraseLength) return setState(() => error = 'كلمة السر يجب ألا تقل عن 8 أحرف');
                if (confirmTwice && a.text != b.text) return setState(() => error = 'كلمتا السر غير متطابقتين');
                Navigator.pop(ctx, a.text);
              },
              child: const Text('متابعة'),
            ),
          ],
        ),
      ),
    );
    a.dispose();
    b.dispose();
    return result;
  }

  Future<void> _backup(BuildContext context, WidgetRef ref) async {
    final pass = await _askPassphrase(context, confirmTwice: true, title: 'نسخة احتياطية مشفّرة');
    if (pass == null || !context.mounted) return;
    final file = await guarded<File>(context, () => ref.read(backupServiceProvider).createBackup(pass));
    if (file == null || !context.mounted) return;
    await guarded(context, () => ref.read(exportServiceProvider).shareFile(file, subject: 'نسخة احتياطية - مدرسة عمر بن الخطاب'));
  }

  Future<void> _restore(BuildContext context, WidgetRef ref) async {
    final ok = await confirm(context, title: 'استعادة نسخة احتياطية', message: 'ستُستبدل كل بيانات هذا الجهاز ببيانات النسخة المختارة عند إعادة تشغيل التطبيق. يُحتفظ بنسخة من البيانات الحالية للطوارئ. هل تريدين المتابعة؟', confirmLabel: 'متابعة', destructive: true);
    if (!ok || !context.mounted) return;
    final picked = await FilePicker.platform.pickFiles(type: FileType.any);
    final path = picked?.files.single.path;
    if (path == null || !context.mounted) return;
    final pass = await _askPassphrase(context, confirmTwice: false, title: 'كلمة سر النسخة');
    if (pass == null || !context.mounted) return;
    final schema = ref.read(databaseProvider).schemaVersion;
    try {
      await ref.read(backupServiceProvider).stageRestore(File(path), pass, maxSchemaVersion: schema);
    } catch (e) {
      if (context.mounted) showMessage(context, arabicMessageFor(e), error: true);
      return;
    }
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 44),
        title: const Text('النسخة جاهزة'),
        content: const Text('أغلقي التطبيق تماماً (من قائمة التطبيقات الأخيرة) ثم افتحيه من جديد ليتم استبدال البيانات.', style: TextStyle(height: 1.7)),
        actions: [FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(96, 44)), onPressed: () => SystemNavigator.pop(), child: const Text('إغلاق التطبيق'))],
      ),
    );
  }
}
