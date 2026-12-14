import 'package:excel/excel.dart';

import '../../domain/report_model.dart';

/// Any [Report] -> one right-to-left .xlsx sheet (sections stacked, with a styled header row).
class ExcelExporter {
  static List<int> report(Report r) {
    final excel = Excel.createExcel();
    final name = sheetName(r.title);
    excel.rename('Sheet1', name);
    final sheet = excel[name];
    sheet.isRTL = true;

    CellStyle? safe(CellStyle Function() make) {
      try {
        return make();
      } catch (_) {
        return null; // styling is cosmetic: never lose the data because of it
      }
    }

    final titleStyle = safe(() => CellStyle(bold: true, fontSize: 16, fontColorHex: ExcelColor.fromHexString('FF123D2D')));
    final sectionStyle = safe(() => CellStyle(bold: true, fontSize: 13, fontColorHex: ExcelColor.fromHexString('FF123D2D')));
    final headerStyle = safe(() => CellStyle(
          bold: true,
          fontColorHex: ExcelColor.white,
          backgroundColorHex: ExcelColor.fromHexString('FF123D2D'),
          horizontalAlign: HorizontalAlign.Center,
        ));
    final labelStyle = safe(() => CellStyle(bold: true, backgroundColorHex: ExcelColor.fromHexString('FFEDE4D2')));

    var maxCols = 2;
    void put(List<CellValue?> row, {CellStyle? style}) {
      sheet.appendRow(row);
      if (row.length > maxCols) maxCols = row.length;
      if (style != null) {
        final rowIndex = sheet.maxRows - 1;
        for (var c = 0; c < row.length; c++) {
          sheet.cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: rowIndex)).cellStyle = style;
        }
      }
    }

    put([TextCellValue('مدرسة عمر بن الخطاب')], style: titleStyle);
    put([TextCellValue(r.title)], style: titleStyle);
    if (r.subtitle.isNotEmpty) put([TextCellValue(r.subtitle)]);
    final widths = <int, int>{};
    void measure(Iterable<String> cells) {
      var i = 0;
      for (final c in cells) {
        if (c.length > (widths[i] ?? 0)) widths[i] = c.length;
        i++;
      }
    }

    for (final s in r.sections) {
      put([TextCellValue(' ')]); // spacer row (an empty list would add no row at all)
      if (s.title != null) put([TextCellValue(s.title!)], style: sectionStyle);
      for (final e in s.summary.entries) {
        put([TextCellValue(e.key), _cell(e.value)], style: null);
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: sheet.maxRows - 1)).cellStyle = labelStyle;
        measure([e.key, e.value]);
      }
      if (s.hasTable) {
        put([for (final c in s.columns) TextCellValue(c)], style: headerStyle);
        measure(s.columns);
        for (final row in s.rows) {
          put([for (final v in row) _cell(v)]);
          measure(row);
        }
      }
    }

    for (var c = 0; c < maxCols; c++) {
      sheet.setColumnWidth(c, ((widths[c] ?? 10) + 4).clamp(10, 48).toDouble());
    }
    return excel.encode() ?? const <int>[];
  }

  /// Whole numbers become real numeric cells (so totals work in Excel); everything else stays text.
  static CellValue _cell(String v) {
    final n = int.tryParse(v);
    return n == null ? TextCellValue(v) : IntCellValue(n);
  }

  /// Excel sheet names: max 31 chars, none of  [ ] : * ? / \
  static String sheetName(String title) {
    final cleaned = title.replaceAll(RegExp(r'[\[\]:*?/\\]'), ' ').trim();
    final name = cleaned.isEmpty ? 'تقرير' : cleaned;
    return name.length > 31 ? name.substring(0, 31) : name;
  }
}
