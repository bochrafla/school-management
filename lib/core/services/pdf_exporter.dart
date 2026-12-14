import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../data/models.dart';
import '../../domain/enums.dart';
import '../../domain/report_model.dart';
import '../l10n/arabic_format.dart';
import '../l10n/strings.dart';

/// Arabic RTL PDFs.
///
/// * Font: Amiri. The pdf package shapes Arabic itself (joined letters via presentation forms), which
///   needs a font that contains them. Amiri has 139/141; the app's UI font Tajawal has only 89/141,
///   so it would print broken letters. Do not swap the font without re-checking glyph coverage.
/// * pw.Table always lays columns out left-to-right, so columns are reversed here to put the first
///   column on the right. pw.Row/Column follow the page's RTL direction automatically.
class PdfExporter {
  static pw.Font? _regular, _bold;
  static pw.MemoryImage? _logo;

  static final _green = PdfColor.fromHex('#123D2D');
  static final _gold = PdfColor.fromHex('#D4AF62');
  static final _beige = PdfColor.fromHex('#EDE4D2');
  static final _ivory = PdfColor.fromHex('#F8F4E9');

  static Future<void> _load() async {
    _regular ??= pw.Font.ttf(await rootBundle.load('assets/fonts/Amiri-Regular.ttf'));
    _bold ??= pw.Font.ttf(await rootBundle.load('assets/fonts/Amiri-Bold.ttf'));
    _logo ??= pw.MemoryImage((await rootBundle.load('assets/images/logo.png')).buffer.asUint8List());
  }

  static pw.PageTheme _theme(PdfPageFormat format) => pw.PageTheme(
        pageFormat: format,
        margin: const pw.EdgeInsets.fromLTRB(28, 28, 28, 36),
        theme: pw.ThemeData.withFont(base: _regular!, bold: _bold!),
        textDirection: pw.TextDirection.rtl,
      );

  static pw.Widget _footer(pw.Context ctx) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 8),
        child: pw.Center(child: pw.Text('${S.appName}  ·  صفحة ${ctx.pageNumber} من ${ctx.pagesCount}', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700))),
      );

  static pw.Widget _header(String title, String subtitle) => pw.Column(children: [
        pw.Image(_logo!, width: 54, height: 54),
        pw.SizedBox(height: 4),
        pw.Text(S.appName, style: pw.TextStyle(font: _bold, fontSize: 16, color: _green)),
        pw.SizedBox(height: 6),
        pw.Text(title, style: pw.TextStyle(font: _bold, fontSize: 19)),
        if (subtitle.isNotEmpty) pw.Text(subtitle, style: const pw.TextStyle(fontSize: 12, color: PdfColors.grey700)),
        pw.Text('تاريخ الإصدار: ${ArabicFormat.fullDate(DateTime.now())}', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
        pw.SizedBox(height: 6),
        pw.Divider(color: _gold, thickness: 1.5),
      ]);

  /// Any [Report] -> A4 PDF.
  static Future<Uint8List> report(Report r) async {
    await _load();
    final doc = pw.Document(title: r.title, author: S.appName, creator: S.appName);
    doc.addPage(pw.MultiPage(
      pageTheme: _theme(PdfPageFormat.a4),
      footer: _footer,
      build: (ctx) => [
        _header(r.title, r.subtitle),
        for (final s in r.sections) ..._section(ctx, s),
      ],
    ));
    return doc.save();
  }

  static List<pw.Widget> _section(pw.Context ctx, ReportSection s) => [
        if (s.title != null)
          pw.Container(
            width: double.infinity,
            margin: const pw.EdgeInsets.only(top: 14, bottom: 6),
            padding: const pw.EdgeInsets.only(bottom: 3),
            decoration: pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _beige, width: 1))),
            child: pw.Text(s.title!, style: pw.TextStyle(font: _bold, fontSize: 14, color: _green)),
          ),
        if (s.summary.isNotEmpty) _keyValues(s.summary),
        if (s.hasTable) ...[if (s.summary.isNotEmpty) pw.SizedBox(height: 6), _table(ctx, s)],
        if (s.hasTable && s.rows.isEmpty) pw.Padding(padding: const pw.EdgeInsets.only(top: 4), child: pw.Text('لا توجد بيانات', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600))),
      ];

  /// label (right) : value (left)
  static pw.Widget _keyValues(Map<String, String> data) => pw.Table(
        columnWidths: {0: const pw.FlexColumnWidth(1.2), 1: const pw.FlexColumnWidth(1)},
        border: pw.TableBorder(horizontalInside: pw.BorderSide(color: _beige, width: 0.5)),
        children: [
          for (final e in data.entries)
            pw.TableRow(children: [
              pw.Padding(padding: const pw.EdgeInsets.symmetric(vertical: 3, horizontal: 4), child: pw.Align(alignment: pw.Alignment.centerRight, child: pw.Text(e.value, style: pw.TextStyle(font: _bold, fontSize: 11), textDirection: pw.TextDirection.rtl))),
              pw.Padding(padding: const pw.EdgeInsets.symmetric(vertical: 3, horizontal: 4), child: pw.Align(alignment: pw.Alignment.centerRight, child: pw.Text(e.key, style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700), textDirection: pw.TextDirection.rtl))),
            ]),
        ],
      );

  static pw.Widget _table(pw.Context ctx, ReportSection s) {
    final n = s.columns.length;
    // column weight ~ longest text, so wide columns (names, notes) get more room
    final weights = <int, pw.TableColumnWidth>{};
    for (var c = 0; c < n; c++) {
      var longest = s.columns[c].length;
      for (final row in s.rows) {
        if (row[c].length > longest) longest = row[c].length;
      }
      weights[n - 1 - c] = pw.FlexColumnWidth(longest.clamp(4, 28).toDouble()); // reversed index
    }
    return pw.TableHelper.fromTextArray(
      context: ctx,
      headers: s.columns.reversed.toList(),
      data: [for (final row in s.rows) row.reversed.toList()],
      columnWidths: weights,
      border: pw.TableBorder.all(color: _beige, width: 0.5),
      headerStyle: pw.TextStyle(font: _bold, fontSize: 10, color: PdfColors.white),
      headerDecoration: pw.BoxDecoration(color: _green),
      headerDirection: pw.TextDirection.rtl,
      tableDirection: pw.TextDirection.rtl,
      headerAlignment: pw.Alignment.center,
      cellAlignment: pw.Alignment.centerRight,
      cellStyle: const pw.TextStyle(fontSize: 9.5),
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      oddRowDecoration: pw.BoxDecoration(color: _ivory),
    );
  }

  /// A5 payment receipt.
  static Future<Uint8List> receipt(ReceiptData d) async {
    await _load();
    final doc = pw.Document(title: 'وصل دفع ${d.receiptNo}', author: S.appName);
    final month = _monthName(d.period);
    final rows = <(String, String)>[
      ('رقم الوصل', d.receiptNo),
      ('تاريخ الدفع', d.paidOn),
      ('الطالبة', '${d.studentName} (${d.studentCode})'),
      ('الاشتراك عن شهر', month),
      ('المبلغ المدفوع', ArabicFormat.dzd(d.amount)),
      ('طريقة الدفع', d.method.label),
      ('عدد الحصص المغطاة', '${d.coveredSessions}'),
      ('حالة الاشتراك', d.status == PaymentStatus.paid ? 'مدفوع بالكامل' : 'دفع جزئي'),
      if (d.remaining > 0) ('المتبقي', ArabicFormat.dzd(d.remaining)),
      if (d.notes != null) ('ملاحظات', d.notes!),
    ];
    doc.addPage(pw.Page(
      pageTheme: _theme(PdfPageFormat.a5),
      build: (ctx) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        _header('وصل دفع', month),
        pw.SizedBox(height: 8),
        pw.Table(
          columnWidths: {0: const pw.FlexColumnWidth(1.3), 1: const pw.FlexColumnWidth(1)},
          border: pw.TableBorder(horizontalInside: pw.BorderSide(color: _beige, width: 0.6), bottom: pw.BorderSide(color: _beige, width: 0.6), top: pw.BorderSide(color: _beige, width: 0.6)),
          children: [
            for (final (k, v) in rows)
              pw.TableRow(children: [
                pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Align(alignment: pw.Alignment.centerRight, child: pw.Text(v, style: pw.TextStyle(font: _bold, fontSize: 12), textDirection: pw.TextDirection.rtl))),
                pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Align(alignment: pw.Alignment.centerRight, child: pw.Text(k, style: const pw.TextStyle(fontSize: 12, color: PdfColors.grey700), textDirection: pw.TextDirection.rtl))),
              ]),
          ],
        ),
        pw.Spacer(),
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Text('المعلمة: ${d.teacherName}', style: pw.TextStyle(font: _bold, fontSize: 12)),
          pw.Text('التوقيع: ..............................', style: const pw.TextStyle(fontSize: 12)),
        ]),
      ]),
    ));
    return doc.save();
  }

  static String _monthName(String period) {
    final p = period.split('-');
    return '${ArabicFormat.months[int.parse(p[1]) - 1]} ${p[0]}';
  }
}
