import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/models.dart';
import '../../domain/report_model.dart';
import 'excel_exporter.dart';
import 'pdf_exporter.dart';

/// Builds a PDF / Excel file in the app's temp folder and opens the system share sheet
/// (save to Files, WhatsApp, e-mail, print ...). Works offline: nothing is uploaded by the app.
class ExportService {
  static String _stamp() {
    final n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${n.year}${two(n.month)}${two(n.day)}_${two(n.hour)}${two(n.minute)}';
  }

  static String _safe(String? name, String fallback) {
    final ascii = (name ?? fallback).replaceAll(RegExp(r'[^A-Za-z0-9_\-]'), '_');
    return ascii.isEmpty ? fallback : ascii;
  }

  Future<File> _write(String fileName, List<int> bytes) async {
    final dir = Directory(p.join((await getTemporaryDirectory()).path, 'exports'));
    await dir.create(recursive: true);
    final file = File(p.join(dir.path, fileName));
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  Future<void> shareReportPdf(Report r) async {
    final bytes = await PdfExporter.report(r);
    final f = await _write('${_safe(r.fileName, 'report')}_${_stamp()}.pdf', bytes);
    await Share.shareXFiles([XFile(f.path, mimeType: 'application/pdf')], subject: r.title);
  }

  Future<void> shareReportExcel(Report r) async {
    final bytes = ExcelExporter.report(r);
    final f = await _write('${_safe(r.fileName, 'report')}_${_stamp()}.xlsx', bytes);
    await Share.shareXFiles(
      [XFile(f.path, mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet')],
      subject: r.title,
    );
  }

  Future<void> shareReceipt(ReceiptData d) async {
    final bytes = await PdfExporter.receipt(d);
    final f = await _write('receipt_${_safe(d.receiptNo, 'receipt')}.pdf', bytes);
    await Share.shareXFiles([XFile(f.path, mimeType: 'application/pdf')], subject: 'وصل دفع ${d.receiptNo}');
  }

  Future<void> shareFile(File file, {String? subject}) =>
      Share.shareXFiles([XFile(file.path, mimeType: 'application/octet-stream')], subject: subject);

  /// Exports contain personal data: delete anything older than a day at every app start.
  static Future<void> purgeOldExports() async {
    try {
      final dir = Directory(p.join((await getTemporaryDirectory()).path, 'exports'));
      if (!await dir.exists()) return;
      final cutoff = DateTime.now().subtract(const Duration(days: 1));
      await for (final e in dir.list()) {
        if (e is File && (await e.lastModified()).isBefore(cutoff)) await e.delete();
      }
    } catch (_) {/* best effort */}
  }
}
