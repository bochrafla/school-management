/// A report is a title + sections. Every section is a table (plus an optional summary), so ONE PDF
/// renderer and ONE Excel renderer can print every report the school needs.
class Report {
  const Report({required this.title, required this.subtitle, required this.sections, this.fileName});
  final String title;
  final String subtitle; // e.g. "شهر ديسمبر 2026 · الفوج الأول"
  final List<ReportSection> sections;
  final String? fileName;
}

class ReportSection {
  const ReportSection({this.title, this.columns = const [], this.rows = const [], this.summary = const {}});
  final String? title;
  final List<String> columns;
  final List<List<String>> rows;

  /// Label -> value lines shown above the table (totals, rates ...).
  final Map<String, String> summary;

  bool get hasTable => columns.isNotEmpty;
}
