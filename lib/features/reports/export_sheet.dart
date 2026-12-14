import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui_helpers.dart';
import '../../domain/report_model.dart';

/// "Export as PDF / Excel" sheet. [build] is called when a format is chosen, so the report always
/// reflects the data at that moment.
Future<void> showExportSheet(BuildContext context, WidgetRef ref, Future<Report> Function() build) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    backgroundColor: AppColors.ivory,
    builder: (_) => _ExportSheet(build: build),
  );
}

class _ExportSheet extends ConsumerStatefulWidget {
  const _ExportSheet({required this.build});
  final Future<Report> Function() build;

  @override
  ConsumerState<_ExportSheet> createState() => _ExportSheetState();
}

class _ExportSheetState extends ConsumerState<_ExportSheet> {
  bool _busy = false;

  Future<void> _export(bool pdf) async {
    setState(() => _busy = true);
    try {
      final report = await widget.build();
      final service = ref.read(exportServiceProvider);
      if (pdf) {
        await service.shareReportPdf(report);
      } else {
        await service.shareReportExcel(report);
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showMessage(context, arabicMessageFor(e), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('تصدير التقرير', style: AppText.pageTitle),
            const SizedBox(height: 4),
            const Text('يُنشأ الملف على هذا الجهاز ثم تختارين أين تحفظينه أو ترسلينه.', style: AppText.statLabel),
            const SizedBox(height: 16),
            if (_busy)
              const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))
            else ...[
              FilledButton.icon(onPressed: () => _export(true), icon: const Icon(Icons.picture_as_pdf_rounded), label: const Text('PDF')),
              const SizedBox(height: 10),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: AppColors.goldDeep),
                onPressed: () => _export(false),
                icon: const Icon(Icons.table_chart_rounded),
                label: const Text('Excel'),
              ),
            ],
          ]),
        ),
      );
}
